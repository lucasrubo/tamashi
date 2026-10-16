#include "appwindows.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QMutex>

#include <shellapi.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <propsys.h>

namespace {

// PKEY_AppUserModel_ID, sem depender de INITGUID/propkey.h
const PROPERTYKEY kAppUserModelId = {{0x9F4C2855, 0x9F79, 0x4B39, {0xA8, 0xD0, 0xE1, 0xD4, 0x2D, 0xE1, 0xD5, 0xF3}}, 5};

DWORD processOf(HWND hwnd)
{
    DWORD pid = 0;
    GetWindowThreadProcessId(hwnd, &pid);
    return pid;
}

QString imagePath(DWORD pid)
{
    HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!p)
        return {};
    wchar_t buf[MAX_PATH * 2];
    DWORD len = DWORD(std::size(buf));
    QString path;
    if (QueryFullProcessImageNameW(p, 0, buf, &len))
        path = QString::fromWCharArray(buf, int(len));
    CloseHandle(p);
    return path;
}

// O bitmap do shell vem em BGRA pré-multiplicado; fromHBITMAP perde o alfa.
QImage fromArgbBitmap(HBITMAP bmp)
{
    BITMAP bm{};
    if (!GetObjectW(bmp, sizeof(bm), &bm) || bm.bmBitsPixel != 32)
        return QImage::fromHBITMAP(bmp);

    QImage img(bm.bmWidth, bm.bmHeight, QImage::Format_ARGB32_Premultiplied);
    BITMAPINFO bi{};
    bi.bmiHeader.biSize = sizeof(bi.bmiHeader);
    bi.bmiHeader.biWidth = bm.bmWidth;
    bi.bmiHeader.biHeight = -bm.bmHeight; // de cima para baixo
    bi.bmiHeader.biPlanes = 1;
    bi.bmiHeader.biBitCount = 32;
    bi.bmiHeader.biCompression = BI_RGB;
    HDC dc = GetDC(nullptr);
    const int lines = GetDIBits(dc, bmp, 0, bm.bmHeight, img.bits(), &bi, DIB_RGB_COLORS);
    ReleaseDC(nullptr, dc);
    if (lines != bm.bmHeight)
        return QImage::fromHBITMAP(bmp);

    // Ícones antigos sem canal alfa: tudo zero significa opaco.
    bool anyAlpha = false;
    for (int y = 0; y < img.height() && !anyAlpha; ++y) {
        const auto *row = reinterpret_cast<const QRgb *>(img.constScanLine(y));
        for (int x = 0; x < img.width(); ++x) {
            if (qAlpha(row[x])) {
                anyAlpha = true;
                break;
            }
        }
    }
    if (!anyAlpha)
        img = img.convertToFormat(QImage::Format_RGB32);
    return img;
}

QImage fromShellItem(IShellItem *item, int size)
{
    QImage img;
    IShellItemImageFactory *factory = nullptr;
    if (SUCCEEDED(item->QueryInterface(IID_PPV_ARGS(&factory)))) {
        HBITMAP bmp = nullptr;
        if (SUCCEEDED(factory->GetImage({size, size}, SIIGBF_ICONONLY, &bmp))) {
            img = fromArgbBitmap(bmp);
            DeleteObject(bmp);
        }
        factory->Release();
    }
    return img;
}

// Ícone de um arquivo de ícone (exe, dll, ico) no índice dado; aceita
// variáveis de ambiente (%SystemRoot%...), comuns em atalhos.
QImage iconAt(const QString &location, int index, int size)
{
    if (location.isEmpty())
        return {};
    wchar_t expanded[MAX_PATH * 2];
    if (!ExpandEnvironmentStringsW(reinterpret_cast<LPCWSTR>(location.utf16()), expanded, MAX_PATH * 2))
        return {};
    HICON big = nullptr;
    QImage img;
    if (SHDefExtractIconW(expanded, index, 0, &big, nullptr, MAKELONG(size, 0)) == S_OK && big) {
        img = QImage::fromHICON(big);
        DestroyIcon(big);
    }
    return img;
}

// Atalho (.lnk): o ícone que ele declara; sem ícone próprio, o do alvo
// (exe, pasta ou app da Store, que vem como item do shell:AppsFolder).
QImage linkIcon(const QString &path, int size)
{
    QImage img;
    IShellLinkW *link = nullptr;
    if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&link))))
        return img;
    IPersistFile *file = nullptr;
    if (SUCCEEDED(link->QueryInterface(IID_PPV_ARGS(&file)))) {
        if (SUCCEEDED(file->Load(reinterpret_cast<LPCOLESTR>(path.utf16()), STGM_READ))) {
            wchar_t location[MAX_PATH * 2] = {};
            int index = 0;
            if (SUCCEEDED(link->GetIconLocation(location, MAX_PATH * 2, &index)) && location[0])
                img = iconAt(QString::fromWCharArray(location), index, size);
            PIDLIST_ABSOLUTE pidl = nullptr;
            if (img.isNull() && SUCCEEDED(link->GetIDList(&pidl)) && pidl) {
                IShellItem *item = nullptr;
                if (SUCCEEDED(SHCreateItemFromIDList(pidl, IID_PPV_ARGS(&item)))) {
                    img = fromShellItem(item, size);
                    item->Release();
                }
                CoTaskMemFree(pidl);
            }
        }
        file->Release();
    }
    link->Release();
    return img;
}

// Atalho de internet (.url, ex.: jogos da Steam): IconFile e IconIndex.
QImage urlIcon(const QString &path, int size)
{
    QString location;
    int index = 0;
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};
    for (const QByteArray &raw : f.readAll().split('\n')) {
        const QString line = QString::fromLocal8Bit(raw).trimmed();
        if (line.startsWith(QLatin1StringView("IconFile="), Qt::CaseInsensitive))
            location = line.mid(9);
        else if (line.startsWith(QLatin1StringView("IconIndex="), Qt::CaseInsensitive))
            index = line.mid(10).toInt();
    }
    return iconAt(location, index, size);
}

QMutex g_cacheLock;
QHash<QString, QImage> g_iconCache;

} // namespace

namespace appwin {

QString exePath(HWND hwnd)
{
    const DWORD pid = processOf(hwnd);
    QString path = imagePath(pid);
    if (!path.endsWith(QLatin1StringView("ApplicationFrameHost.exe"), Qt::CaseInsensitive))
        return path;

    // Quadro de app da Store: o app real é a CoreWindow filha, de outro processo.
    struct Find { DWORD frame; DWORD found; } f{pid, 0};
    EnumChildWindows(hwnd, [](HWND child, LPARAM lp) -> BOOL {
        auto *f = reinterpret_cast<Find *>(lp);
        const DWORD p = processOf(child);
        if (p != f->frame) {
            f->found = p;
            return FALSE;
        }
        return TRUE;
    }, reinterpret_cast<LPARAM>(&f));
    return f.found ? imagePath(f.found) : path;
}

QString friendlyName(const QString &exe)
{
    if (exe.isEmpty())
        return {};
    const std::wstring w = exe.toStdWString();
    DWORD dummy = 0;
    const DWORD size = GetFileVersionInfoSizeW(w.c_str(), &dummy);
    if (size) {
        QByteArray data(int(size), Qt::Uninitialized);
        if (GetFileVersionInfoW(w.c_str(), 0, size, data.data())) {
            struct Lang { WORD lang; WORD cp; } *langs = nullptr;
            UINT langLen = 0;
            if (VerQueryValueW(data.data(), L"\\VarFileInfo\\Translation",
                               reinterpret_cast<void **>(&langs), &langLen) && langLen >= sizeof(Lang)) {
                wchar_t key[64];
                swprintf_s(key, L"\\StringFileInfo\\%04x%04x\\FileDescription", langs[0].lang, langs[0].cp);
                wchar_t *desc = nullptr;
                UINT descLen = 0;
                if (VerQueryValueW(data.data(), key, reinterpret_cast<void **>(&desc), &descLen) && descLen > 1)
                    return QString::fromWCharArray(desc).trimmed();
            }
        }
    }
    return QFileInfo(exe).completeBaseName();
}

QString appUserModelId(HWND hwnd)
{
    QString id;
    IPropertyStore *store = nullptr;
    if (SUCCEEDED(SHGetPropertyStoreForWindow(hwnd, IID_PPV_ARGS(&store)))) {
        PROPVARIANT pv;
        PropVariantInit(&pv);
        if (SUCCEEDED(store->GetValue(kAppUserModelId, &pv)) && pv.vt == VT_LPWSTR && pv.pwszVal)
            id = QString::fromWCharArray(pv.pwszVal);
        PropVariantClear(&pv);
        store->Release();
    }
    return id;
}

QImage icon(HWND hwnd, int size)
{
    const QString aumid = appUserModelId(hwnd);
    const QString exe = exePath(hwnd);
    const QString key = (aumid.isEmpty() ? QStringLiteral("exe:") + exe.toLower() : QStringLiteral("aumid:") + aumid)
                        + u'@' + QString::number(size);
    {
        QMutexLocker lock(&g_cacheLock);
        if (auto it = g_iconCache.constFind(key); it != g_iconCache.cend())
            return *it;
    }

    QImage img;
    IShellItem *item = nullptr;
    if (!aumid.isEmpty()
        && SUCCEEDED(SHCreateItemInKnownFolder(FOLDERID_AppsFolder, 0,
                                               reinterpret_cast<LPCWSTR>(aumid.utf16()),
                                               IID_PPV_ARGS(&item)))) {
        img = fromShellItem(item, size);
        item->Release();
        item = nullptr;
    }
    if (img.isNull() && !exe.isEmpty()
        && SUCCEEDED(SHCreateItemFromParsingName(reinterpret_cast<LPCWSTR>(exe.utf16()), nullptr,
                                                 IID_PPV_ARGS(&item)))) {
        img = fromShellItem(item, size);
        item->Release();
    }
    if (img.isNull()) {
        DWORD_PTR h = 0;
        SendMessageTimeoutW(hwnd, WM_GETICON, ICON_BIG, 0, SMTO_ABORTIFHUNG, 50, &h);
        if (!h)
            h = GetClassLongPtrW(hwnd, GCLP_HICON);
        if (h)
            img = QImage::fromHICON(reinterpret_cast<HICON>(h));
    }

    QMutexLocker lock(&g_cacheLock);
    g_iconCache.insert(key, img);
    return img;
}

QImage appsFolderIcon(const QString &parsingName, int size)
{
    const QString key = QStringLiteral("aumid:") + parsingName + u'@' + QString::number(size);
    {
        QMutexLocker lock(&g_cacheLock);
        if (auto it = g_iconCache.constFind(key); it != g_iconCache.cend())
            return *it;
    }
    QImage img;
    IShellItem *item = nullptr;
    if (SUCCEEDED(SHCreateItemInKnownFolder(FOLDERID_AppsFolder, 0,
                                            reinterpret_cast<LPCWSTR>(parsingName.utf16()),
                                            IID_PPV_ARGS(&item)))) {
        img = fromShellItem(item, size);
        item->Release();
    }
    QMutexLocker lock(&g_cacheLock);
    g_iconCache.insert(key, img);
    return img;
}

QImage fileIcon(const QString &path, int size)
{
    QImage img;
    IShellItem *item = nullptr;
    const QString native = QDir::toNativeSeparators(path);
    // Atalhos: o ícone do que eles abrem. O do shell às vezes vem genérico
    // (app da Store, ícone em %SystemRoot%, .url da Steam).
    const QString suffix = QFileInfo(path).suffix().toLower();
    if (suffix == u"lnk")
        img = linkIcon(native, size);
    else if (suffix == u"url")
        img = urlIcon(native, size);
    if (img.isNull() && SUCCEEDED(SHCreateItemFromParsingName(reinterpret_cast<LPCWSTR>(native.utf16()), nullptr,
                                                              IID_PPV_ARGS(&item)))) {
        img = fromShellItem(item, size);
        item->Release();
    }
    return img;
}

} // namespace appwin
