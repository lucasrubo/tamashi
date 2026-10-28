#include "appwindows.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QHash>
#include <QMutex>
#include <QScreen>
#include <QStringList>

#include <dwmapi.h>
#include <shellapi.h>
#include <winioctl.h>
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

QImage shellImage(IShellItem *item, int size)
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

// Caixa do que não é transparente (imagem sem alfa: ela toda).
QRect opaqueBox(const QImage &img)
{
    if (!img.hasAlphaChannel())
        return img.rect();
    const QImage argb = img.convertToFormat(QImage::Format_ARGB32);
    int l = argb.width(), t = argb.height(), r = -1, b = -1;
    for (int y = 0; y < argb.height(); ++y) {
        const auto *row = reinterpret_cast<const QRgb *>(argb.constScanLine(y));
        for (int x = 0; x < argb.width(); ++x) {
            if (qAlpha(row[x]) > 8) {
                l = qMin(l, x);
                r = qMax(r, x);
                t = qMin(t, y);
                b = qMax(b, y);
            }
        }
    }
    return r < 0 ? QRect() : QRect(QPoint(l, t), QPoint(r, b));
}

QImage fromShellItem(IShellItem *item, int size)
{
    // Grande: pede o 256 (jumbo) e reduz uma vez com filtro de qualidade; o shell
    // esticaria um ícone de 32/48 até o tamanho pedido. Se o 256 vier com o ícone
    // pequeno no meio de uma tela vazia (o exe não tem 256), fica com o do tamanho.
    // Sem 256, o shell desenha o ícone pequeno dentro de uma moldura cinza que
    // ocupa a tela toda (exe Delphi com só 16/32 px): por isso mede o conteúdo
    // longe da borda, onde a moldura não entra.
    if (size > 48 && size < 256) {
        QImage jumbo = shellImage(item, 256);
        if (!jumbo.isNull()) {
            const int margin = jumbo.width() / 16;
            const QRect box = opaqueBox(jumbo.copy(jumbo.rect().adjusted(margin, margin, -margin, -margin)));
            const int big = jumbo.width() * 6 / 10;
            if (box.width() >= big || box.height() >= big)
                return jumbo.scaled(size, size, Qt::KeepAspectRatio, Qt::SmoothTransformation);
        }
    }
    return shellImage(item, size);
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

#ifndef IO_REPARSE_TAG_APPEXECLINK
#define IO_REPARSE_TAG_APPEXECLINK 0x8000001BL
#endif

// Apelido de execução de app da Store (o "Dia.exe" de 0 KB em
// %LOCALAPPDATA%\Microsoft\WindowsApps): não tem ícone, mas guarda no
// ponto de reparse o app que abre. Devolve o AUMID dele, ou "" se o
// arquivo não é um apelido.
QString aliasAumid(const QString &path)
{
    const HANDLE h = CreateFileW(reinterpret_cast<LPCWSTR>(path.utf16()), 0,
                                 FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr, OPEN_EXISTING,
                                 FILE_FLAG_OPEN_REPARSE_POINT | FILE_FLAG_BACKUP_SEMANTICS, nullptr);
    if (h == INVALID_HANDLE_VALUE)
        return {};
    // Cabeçalho (tag, tamanho, reservado), a versão e strings separadas por
    // \0: pacote, AUMID, exe de verdade...
    alignas(8) BYTE buf[16 * 1024];
    DWORD got = 0;
    const bool ok = DeviceIoControl(h, FSCTL_GET_REPARSE_POINT, nullptr, 0, buf, sizeof(buf), &got, nullptr);
    CloseHandle(h);
    if (!ok || got < 12 || *reinterpret_cast<const ULONG *>(buf) != IO_REPARSE_TAG_APPEXECLINK)
        return {};
    const auto *text = reinterpret_cast<const wchar_t *>(buf + 12);
    const qsizetype count = qsizetype(got - 12) / qsizetype(sizeof(wchar_t));
    const QStringList parts = QString::fromWCharArray(text, count).split(QChar(0));
    return parts.size() > 1 ? parts.at(1) : QString();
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
            // Alvo é um apelido de app da Store: o ícone do app.
            wchar_t target[MAX_PATH * 2] = {};
            if (img.isNull() && SUCCEEDED(link->GetPath(target, MAX_PATH * 2, nullptr, SLGP_RAWPATH)) && target[0]) {
                wchar_t expanded[MAX_PATH * 2];
                if (ExpandEnvironmentStringsW(target, expanded, MAX_PATH * 2)) {
                    const QString aumid = aliasAumid(QString::fromWCharArray(expanded));
                    if (!aumid.isEmpty())
                        img = appwin::appsFolderIcon(aumid, size);
                }
            }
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
    // Com o botão direito num atalho, o Explorer manda o alvo: para app da
    // Store, é o apelido sem ícone.
    // App da Store fixado pelo menu da ilha: "shell:AppsFolder\<AUMID>".
    static const QString appsFolder = QStringLiteral("shell:AppsFolder\\");
    if (native.startsWith(appsFolder, Qt::CaseInsensitive))
        return appsFolderIcon(native.mid(appsFolder.size()), size);
    const QString aumid = suffix == u"exe" ? aliasAumid(native) : QString();
    if (!aumid.isEmpty())
        img = appsFolderIcon(aumid, size);
    else if (suffix == u"lnk")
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

namespace appwin {

bool isAppWindow(HWND hwnd)
{
    if (!IsWindowVisible(hwnd))
        return false;
    const LONG ex = GetWindowLongW(hwnd, GWL_EXSTYLE);
    const bool forced = ex & WS_EX_APPWINDOW;
    if (!forced && (ex & (WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE)))
        return false;
    if (!forced && GetWindow(hwnd, GW_OWNER))
        return false;
    // Ocultas pelo DWM: outras áreas de trabalho virtuais, apps da Store suspensos.
    BOOL cloaked = FALSE;
    DwmGetWindowAttribute(hwnd, DWMWA_CLOAKED, &cloaked, sizeof(cloaked));
    if (cloaked)
        return false;
    if (GetWindowTextLengthW(hwnd) == 0)
        return false;
    DWORD pid = 0;
    GetWindowThreadProcessId(hwnd, &pid);
    if (pid == GetCurrentProcessId())
        return false;
    wchar_t cls[64];
    GetClassNameW(hwnd, cls, 64);
    return wcscmp(cls, L"Progman") != 0 && wcscmp(cls, L"WorkerW") != 0;
}

quint32 processId(HWND hwnd)
{
    return quint32(processOf(hwnd));
}

QString screenName(HMONITOR monitor)
{
    MONITORINFO mi{sizeof(mi)};
    if (!monitor || !GetMonitorInfoW(monitor, &mi))
        return {};
    // Pelo centro do monitor (px físicos). A geometria do Qt é lógica com a
    // origem física: o tamanho vai a físico pela escala da tela.
    const QPoint center((mi.rcMonitor.left + mi.rcMonitor.right) / 2, (mi.rcMonitor.top + mi.rcMonitor.bottom) / 2);
    for (QScreen *s : QGuiApplication::screens()) {
        const QRect g = s->geometry();
        const QSize phys(qRound(g.width() * s->devicePixelRatio()), qRound(g.height() * s->devicePixelRatio()));
        if (QRect(g.topLeft(), phys).contains(center))
            return s->name();
    }
    return {};
}

} // namespace appwin
