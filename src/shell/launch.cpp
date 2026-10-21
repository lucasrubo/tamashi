// O Shell.Application (exdisp.h) precisa do OLE inteiro, que o
// WIN32_LEAN_AND_MEAN do projeto tira do windows.h.
#undef WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <ole2.h>
#include <exdisp.h>
#include <shellapi.h>
#include <shldisp.h>
#include <shlguid.h>
#include <shlobj.h>

#include "launch.h"

#include <QCoreApplication>
#include <QDebug>
#include <QDesktopServices>
#include <QDir>

namespace {

template <typename T>
struct Com {
    T *p = nullptr;
    ~Com()
    {
        if (p)
            p->Release();
    }
    T **put() { return &p; }
    T *operator->() const { return p; }
    explicit operator bool() const { return p != nullptr; }
};

struct Variant {
    VARIANT v;
    Variant() { VariantInit(&v); }
    explicit Variant(const QString &s)
    {
        VariantInit(&v);
        if (!s.isEmpty()) {
            v.vt = VT_BSTR;
            v.bstrVal = SysAllocString(reinterpret_cast<const wchar_t *>(s.utf16()));
        }
    }
    explicit Variant(int i)
    {
        VariantInit(&v);
        v.vt = VT_I4;
        v.lVal = i;
    }
    ~Variant() { VariantClear(&v); }
};

// O Shell.Application da área de trabalho do Explorer (que roda sem
// elevação): o ShellExecute dele abre como o usuário comum. É o caminho que
// a Microsoft indica para um processo elevado abrir algo sem elevar.
bool viaExplorer(const QString &file, const QString &args, const QString &dir, const QString &verb)
{
    const HRESULT init = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
    bool ok = false;
    {
        Com<IShellWindows> windows;
        Com<IDispatch> desktop;
        Com<IServiceProvider> provider;
        Com<IShellBrowser> browser;
        Com<IShellView> view;
        Com<IDispatch> background;
        Com<IShellFolderViewDual> folderView;
        Com<IDispatch> app;
        Com<IShellDispatch2> shell;
        Variant where(CSIDL_DESKTOP), none;
        long hwnd = 0;
        if (SUCCEEDED(CoCreateInstance(CLSID_ShellWindows, nullptr, CLSCTX_LOCAL_SERVER, IID_PPV_ARGS(windows.put())))
            && windows->FindWindowSW(&where.v, &none.v, SWC_DESKTOP, &hwnd, SWFO_NEEDDISPATCH, desktop.put()) == S_OK
            && SUCCEEDED(desktop->QueryInterface(IID_PPV_ARGS(provider.put())))
            && SUCCEEDED(provider->QueryService(SID_STopLevelBrowser, IID_PPV_ARGS(browser.put())))
            && SUCCEEDED(browser->QueryActiveShellView(view.put()))
            && SUCCEEDED(view->GetItemObject(SVGIO_BACKGROUND, IID_PPV_ARGS(background.put())))
            && SUCCEEDED(background->QueryInterface(IID_PPV_ARGS(folderView.put())))
            && SUCCEEDED(folderView->get_Application(app.put()))
            && SUCCEEDED(app->QueryInterface(IID_PPV_ARGS(shell.put())))) {
            BSTR bfile = SysAllocString(reinterpret_cast<const wchar_t *>(file.utf16()));
            Variant vargs(args), vdir(dir), vverb(verb), vshow(SW_SHOWNORMAL);
            ok = SUCCEEDED(shell->ShellExecute(bfile, vargs.v, vdir.v, vverb.v, vshow.v));
            SysFreeString(bfile);
        }
    }
    if (SUCCEEDED(init))
        CoUninitialize();
    return ok;
}

bool direct(const QString &file, const QString &args, const QString &dir, const QString &verb)
{
    const std::wstring f = file.toStdWString(), a = args.toStdWString(), d = dir.toStdWString(), v = verb.toStdWString();
    return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, v.empty() ? L"open" : v.c_str(), f.c_str(),
                                                   a.empty() ? nullptr : a.c_str(), d.empty() ? nullptr : d.c_str(),
                                                   SW_SHOWNORMAL)) > 32;
}

} // namespace

namespace launch {

bool isElevated()
{
    static const bool elevated = [] {
        HANDLE token = nullptr;
        TOKEN_ELEVATION e{};
        DWORD size = 0;
        const bool yes = OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)
                         && GetTokenInformation(token, TokenElevation, &e, sizeof(e), &size) && e.TokenIsElevated;
        if (token)
            CloseHandle(token);
        return yes;
    }();
    return elevated;
}

bool shellExecute(const QString &file, const QString &args, const QString &dir, const QString &verb)
{
    if (!isElevated() || verb == u"runas")
        return direct(file, args, dir, verb);
    if (viaExplorer(file, args, dir, verb))
        return true;
    // Sem o Explorer (reiniciando): abre assim mesmo, já elevado.
    qWarning() << "launch: o Explorer não abriu" << file << "- abrindo como administrador";
    return direct(file, args, dir, verb);
}

void openLater(const QString &file, const QString &args, const QString &dir, const QString &verb)
{
    QMetaObject::invokeMethod(QCoreApplication::instance(), [file, args, dir, verb] {
        if (!shellExecute(file, args, dir, verb))
            qWarning() << "launch: não abriu" << file;
    }, Qt::QueuedConnection);
}

void allowMessages(void *hwnd, std::initializer_list<unsigned> messages)
{
    for (const unsigned msg : messages)
        ChangeWindowMessageFilterEx(static_cast<HWND>(hwnd), msg, MSGFLT_ALLOW, nullptr);
}

void UrlOpener::open(const QUrl &url)
{
    openLater(url.isLocalFile() ? QDir::toNativeSeparators(url.toLocalFile()) : url.toString(QUrl::FullyEncoded));
}

void installUrlHandlers()
{
    if (!isElevated())
        return;
    static UrlOpener opener;
    for (const char *scheme : {"http", "https", "file", "mailto", "ms-settings", "ms-availablenetworks",
                               "ms-settings-connectabledevices", "steam", "tamashi"})
        QDesktopServices::setUrlHandler(QString::fromLatin1(scheme), &opener, "open");
}

} // namespace launch
