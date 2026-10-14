#include "jumplist.h"

#include <QDir>
#include <QFile>

#include <algorithm>

#include <windows.h>
#include <propsys.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shlwapi.h>

namespace jumplist {

namespace {

// Formato do .customDestinations-ms (o mesmo que ferramentas de perícia
// leem): cabeçalho (versão, nº de categorias, reservado) e, por categoria,
// o tipo, os itens e a assinatura de fim 0xBABFFBAB. Cada item é o CLSID do
// objeto (atalho, item de shell) seguido do próprio objeto serializado, que
// o IPersistStream dele sabe ler.
constexpr DWORD kCategoryEnd = 0xBABFFBAB;
enum CategoryType : DWORD { Custom = 0, Known = 1, Tasks = 2 };

// PKEY_Title e PKEY_AppUserModel_IsDestListSeparator, sem depender de INITGUID.
const PROPERTYKEY kTitle = {{0xF29F85E0, 0x4FF9, 0x1068, {0xAB, 0x91, 0x08, 0x00, 0x2B, 0x27, 0xB3, 0xD9}}, 2};
const PROPERTYKEY kSeparator = {{0x9F4C2855, 0x9F79, 0x4B39, {0xA8, 0xD0, 0xE1, 0xD4, 0x2D, 0xE1, 0xD5, 0xF3}}, 6};

template <typename T>
bool readValue(IStream *s, T *out)
{
    ULONG got = 0;
    return SUCCEEDED(s->Read(out, sizeof(T), &got)) && got == sizeof(T);
}

QString normalized(const QString &path)
{
    return QDir::cleanPath(QDir::fromNativeSeparators(path)).toLower();
}

QString stringProperty(IUnknown *obj, const PROPERTYKEY &key)
{
    QString out;
    IPropertyStore *props = nullptr;
    if (SUCCEEDED(obj->QueryInterface(IID_PPV_ARGS(&props)))) {
        PROPVARIANT v;
        PropVariantInit(&v);
        if (SUCCEEDED(props->GetValue(key, &v)) && v.vt == VT_LPWSTR && v.pwszVal)
            out = QString::fromWCharArray(v.pwszVal);
        PropVariantClear(&v);
        props->Release();
    }
    return out;
}

bool isSeparator(IUnknown *obj)
{
    bool out = false;
    IPropertyStore *props = nullptr;
    if (SUCCEEDED(obj->QueryInterface(IID_PPV_ARGS(&props)))) {
        PROPVARIANT v;
        PropVariantInit(&v);
        if (SUCCEEDED(props->GetValue(kSeparator, &v)) && v.vt == VT_BOOL)
            out = v.boolVal != VARIANT_FALSE;
        PropVariantClear(&v);
        props->Release();
    }
    return out;
}

// Lê um item (CLSID + objeto) e o transforma em Item. false = arquivo
// ilegível daqui em diante; item vazio = separador ou tipo desconhecido.
bool readEntry(IStream *s, const QString &category, Item *out)
{
    CLSID clsid;
    if (!readValue(s, &clsid))
        return false;
    IPersistStream *persist = nullptr;
    if (FAILED(CoCreateInstance(clsid, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&persist))))
        return false;
    const bool loaded = SUCCEEDED(persist->Load(s));
    if (loaded && !isSeparator(persist)) {
        out->category = category;
        IShellLinkW *link = nullptr;
        IShellItem *item = nullptr;
        if (SUCCEEDED(persist->QueryInterface(IID_PPV_ARGS(&link)))) {
            wchar_t buf[MAX_PATH * 4] = {};
            if (SUCCEEDED(link->GetPath(buf, int(std::size(buf)), nullptr, 0)))
                out->target = QString::fromWCharArray(buf);
            buf[0] = 0;
            if (SUCCEEDED(link->GetArguments(buf, int(std::size(buf)))))
                out->args = QString::fromWCharArray(buf);
            buf[0] = 0;
            if (SUCCEEDED(link->GetWorkingDirectory(buf, int(std::size(buf)))))
                out->workingDir = QString::fromWCharArray(buf);
            out->title = stringProperty(persist, kTitle);
            if (out->title.isEmpty()) {
                buf[0] = 0;
                if (SUCCEEDED(link->GetDescription(buf, int(std::size(buf)))))
                    out->title = QString::fromWCharArray(buf);
            }
            link->Release();
        } else if (SUCCEEDED(persist->QueryInterface(IID_PPV_ARGS(&item)))) {
            LPWSTR name = nullptr;
            if (SUCCEEDED(item->GetDisplayName(SIGDN_NORMALDISPLAY, &name))) {
                out->title = QString::fromWCharArray(name);
                CoTaskMemFree(name);
            }
            if (SUCCEEDED(item->GetDisplayName(SIGDN_DESKTOPABSOLUTEPARSING, &name))) {
                out->target = QString::fromWCharArray(name);
                CoTaskMemFree(name);
            }
            item->Release();
        }
    }
    persist->Release();
    return loaded;
}

QList<Item> parseFile(const QString &path)
{
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly))
        return {};
    const QByteArray data = f.readAll();
    IStream *s = SHCreateMemStream(reinterpret_cast<const BYTE *>(data.constData()), UINT(data.size()));
    if (!s)
        return {};

    QList<Item> out;
    DWORD version = 0, categories = 0, reserved = 0;
    if (readValue(s, &version) && readValue(s, &categories) && readValue(s, &reserved)) {
        for (DWORD c = 0; c < categories; ++c) {
            DWORD type = 0, count = 0;
            QString name;
            if (!readValue(s, &type))
                break;
            if (type == Custom) {
                WORD chars = 0;
                if (!readValue(s, &chars))
                    break;
                std::wstring buf(chars, L'\0');
                ULONG got = 0;
                if (FAILED(s->Read(buf.data(), chars * sizeof(wchar_t), &got)) || got != chars * sizeof(wchar_t))
                    break;
                name = QString::fromStdWString(buf);
                if (!readValue(s, &count))
                    break;
            } else if (type == Known) {
                // Recentes/Frequentes automáticos: ficam em outro arquivo.
                DWORD id = 0;
                if (!readValue(s, &id))
                    break;
            } else if (type == Tasks) {
                name = QStringLiteral("Tarefas");
                if (!readValue(s, &count))
                    break;
            } else {
                break;
            }
            bool ok = true;
            for (DWORD i = 0; i < count && ok; ++i) {
                Item item;
                ok = readEntry(s, name, &item);
                if (ok && !item.title.isEmpty())
                    out.append(item);
            }
            DWORD end = 0;
            if (!ok || !readValue(s, &end) || end != kCategoryEnd)
                break;
        }
    }
    s->Release();
    // Como na barra do Windows: as listas do app (recentes...) antes das tarefas.
    std::stable_partition(out.begin(), out.end(),
                          [](const Item &i) { return i.category != QStringLiteral("Tarefas"); });
    return out;
}

} // namespace

QList<Item> forExe(const QString &exePath)
{
    if (exePath.isEmpty())
        return {};
    const QString exe = normalized(exePath);
    const QString folder = QDir::cleanPath(qEnvironmentVariable("APPDATA")
        + QStringLiteral("/Microsoft/Windows/Recent/CustomDestinations"));

    // O nome do arquivo é um hash do AppUserModelID; em vez de recalcular,
    // procura o arquivo cujos atalhos apontam para este executável.
    const QFileInfoList files = QDir(folder).entryInfoList({QStringLiteral("*.customDestinations-ms")},
                                                           QDir::Files, QDir::Time);
    for (const QFileInfo &file : files) {
        const QList<Item> items = parseFile(file.absoluteFilePath());
        for (const Item &item : items) {
            if (normalized(item.target) == exe)
                return items;
        }
    }
    return {};
}

bool open(const Item &item)
{
    const std::wstring target = item.target.toStdWString();
    const std::wstring args = item.args.toStdWString();
    const std::wstring dir = item.workingDir.toStdWString();
    return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", target.c_str(),
                                                   args.empty() ? nullptr : args.c_str(),
                                                   dir.empty() ? nullptr : dir.c_str(), SW_SHOWNORMAL)) > 32;
}

} // namespace jumplist
