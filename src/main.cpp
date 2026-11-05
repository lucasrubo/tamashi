#include "windows/appiconprovider.h"
#include "shell/launch.h"
#include "shell/autostart.h"
#include "config/config.h"
#include "config/language.h"
#include "config/presets.h"
#include "diag/diag.h"
#include "shell/shell.h"
#include "windows/docks.h"
#include "shell/pins.h"
#include "account/account.h"
#include "claude/claudesessions.h"
#include "claude/hookinstaller.h"
#include "notes/mcpserver.h"
#include "notes/notes.h"
#include "media/mediaservice.h"
#include "notifications/notifications.h"
#include "system/trayhost.h"
#include "soul/soul_constants.h"
#include "soul/soul_swarm.h"
#include "soul/soulitem.h"
#include "shell/watchdog.h"

#include <QDateTime>
#include <QDir>
#include <QGuiApplication>
#include <QImage>
#include <QQmlApplicationEngine>
#include <QQuickWindow>
#include <QTimer>

#include <windows.h>
#include <shellapi.h>
#include <psapi.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <fcntl.h>
#include <io.h>
#include <cstdlib>
#include <cstring>

// O exe é WIN32; sem janela, a saída vai para o console de quem chamou.
// Com a saída redirecionada (arquivo ou pipe) ela já vale; só sem isso vai ao console.
static void attachStdout()
{
    const HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
    const bool redirected = out && out != INVALID_HANDLE_VALUE
        && GetFileType(out) != FILE_TYPE_CHAR && GetFileType(out) != FILE_TYPE_UNKNOWN;
    if (redirected) {
        const int fd = _open_osfhandle(intptr_t(out), 0);
        if (fd >= 0)
            _dup2(fd, 1);
    } else if (AttachConsole(ATTACH_PARENT_PROCESS)) {
        freopen("CONOUT$", "w", stdout);
    }
}

// --mcp: servidor MCP das notas para as IAs (Claude Desktop, Claude Code...).
// Uma mensagem JSON por linha no stdin, resposta no stdout. Lê e escreve
// direto nos handles (o exe é WIN32: o stdio do C não vem ligado). Não
// depende do Tamashi aberto; a ilha vê as mudanças pelo vigia da pasta.
static int runMcp(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("Tamashi"));
    QCoreApplication::setApplicationName(QStringLiteral("Tamashi"));
    McpServer server(NotesStore::configuredRoot(), QStringLiteral(TAMASHI_VERSION));
    const HANDLE in = GetStdHandle(STD_INPUT_HANDLE);
    const HANDLE out = GetStdHandle(STD_OUTPUT_HANDLE);
    QByteArray pending;
    char buf[65536];
    DWORD got = 0;
    while (ReadFile(in, buf, sizeof(buf), &got, nullptr) && got > 0) {
        pending.append(buf, int(got));
        qsizetype nl;
        while ((nl = pending.indexOf('\n')) >= 0) {
            QByteArray line = pending.left(nl).trimmed();
            pending.remove(0, nl + 1);
            if (line.isEmpty())
                continue;
            QByteArray reply = server.handle(line);
            if (reply.isEmpty())
                continue;
            reply.append('\n');
            DWORD wrote = 0;
            for (qsizetype at = 0; at < reply.size(); at += wrote) {
                if (!WriteFile(out, reply.constData() + at, DWORD(reply.size() - at), &wrote, nullptr) || wrote == 0)
                    return 1;
            }
        }
    }
    return 0;
}

// --soul-dump <full|lite|tiny> <n>: os 12 floats das n primeiras partículas.
static int soulDump(int argc, char *argv[])
{
    if (argc < 4)
        return 1;
    soul::Quality quality = soul::Quality::Full;
    if (strcmp(argv[2], "lite") == 0) quality = soul::Quality::Lite;
    else if (strcmp(argv[2], "tiny") == 0) quality = soul::Quality::Tiny;
    else if (strcmp(argv[2], "full") != 0) return 1;
    attachStdout();
    const soul::Swarm swarm = soul::buildAvatarSwarm(quality);
    const int n = std::min(atoi(argv[3]), swarm.count);
    for (int i = 0; i < n; ++i) {
        const float *rand = &swarm.rand[i * 4], *meta = &swarm.meta[i * 4], *fly = &swarm.fly[i * 4];
        const float *groups[3] = {rand, meta, fly};
        for (int g = 0; g < 3; ++g)
            for (int k = 0; k < 4; ++k)
                printf("%s%.9g", g || k ? " " : "", groups[g][k]);
        printf("\n");
    }
    fflush(stdout);
    return 0;
}

// --grab <out.png> [--size <px de altura>] [--state calm] [--seconds 3] [--quality full]:
// a alma numa janela fora da tela, fundo transparente; salva o quadro depois de `seconds`.
// Depois confere que ela para de verdade: framesRendered com running=false não muda em 1 s.
static int soulGrab(int argc, char *argv[])
{
    if (argc < 3)
        return 1;
    const QString out = QString::fromLocal8Bit(argv[2]);
    int size = 1024;
    double seconds = 3;
    QString state = QStringLiteral("calm"), quality = QStringLiteral("full");
    for (int i = 3; i + 1 < argc; i += 2) {
        if (strcmp(argv[i], "--size") == 0) size = std::max(16, atoi(argv[i + 1]));
        else if (strcmp(argv[i], "--state") == 0) state = QString::fromLocal8Bit(argv[i + 1]);
        else if (strcmp(argv[i], "--seconds") == 0) seconds = std::max(0.1, atof(argv[i + 1]));
        else if (strcmp(argv[i], "--quality") == 0) quality = QString::fromLocal8Bit(argv[i + 1]);
        else return 1;
    }
    attachStdout();

    QQuickWindow::setDefaultAlphaBuffer(true);
    QGuiApplication app(argc, argv);
    namespace c = soul::constants;
    const int width = int(std::lround(size * c::kFrameMinWidth / (c::kFrameTop - c::kFrameBottom)));
    QQuickWindow window;
    window.setFlags(Qt::Tool | Qt::FramelessWindowHint | Qt::WindowDoesNotAcceptFocus);
    window.setColor(Qt::transparent);
    window.setGeometry(-10000, -10000, width, size);
    auto *soul = new SoulItem; // parent depois de construído: o itemChange liga o timer
    soul->setParentItem(window.contentItem());
    soul->setSize(QSizeF(width, size));
    soul->setQuality(quality);
    soul->setSoulState(state);
    window.show();

    int code = 0;
    QTimer::singleShot(int(seconds * 1000), &app, [&] {
        if (!window.grabWindow().save(out)) {
            printf("grab: não salvou %s\n", qPrintable(out));
            code = 1;
        }
        const int before = soul->framesRendered();
        soul->setRunning(false);
        QTimer::singleShot(1000, &app, [&, before] {
            printf("framesRendered: %d em %.1f s rodando; %d depois de 1 s com running=false\n",
                   before, seconds, soul->framesRendered());
            fflush(stdout);
            app.quit();
        });
    });
    app.exec();
    return code;
}

int main(int argc, char *argv[])
{
    if (argc >= 2 && qstrcmp(argv[1], "--watchdog") == 0)
        return runWatchdog(argc, argv);

    if (argc >= 3 && qstrcmp(argv[1], "--toast") == 0)
        return runToastActivate(argc, argv);

    if (argc >= 2 && qstrcmp(argv[1], "--soul-dump") == 0)
        return soulDump(argc, argv);

    if (argc >= 2 && qstrcmp(argv[1], "--grab") == 0)
        return soulGrab(argc, argv);

    // --crash-test: cai de propósito (acesso a ponteiro nulo) para testar o
    // relatório de crash de ponta a ponta, sem mexer no Tamashi aberto.
    if (argc >= 2 && qstrcmp(argv[1], "--crash-test") == 0) {
        QCoreApplication app(argc, argv);
        diag::installLog();
        diag::installCrashHandler();
        spawnWatchdog(false);
        qWarning("crash-test: caindo de propósito");
        Sleep(1000); // o vigia já está esperando
        *static_cast<volatile int *>(nullptr) = 1;
        return 0;
    }

    if (argc >= 2 && qstrcmp(argv[1], "--mcp") == 0)
        return runMcp(argc, argv);

    // --send-diag: uma rodada de envio (ping, crashes pendentes e log) e sai,
    // sem esperar o minuto do app nem mexer no Tamashi aberto.
    if (argc >= 2 && qstrcmp(argv[1], "--send-diag") == 0) {
        QCoreApplication app(argc, argv);
        diag::installLog();
        diag::Uploader uploader;
        uploader.runOnce(true, [] { QCoreApplication::quit(); });
        QTimer::singleShot(60000, &app, [] { QCoreApplication::quit(); });
        return app.exec();
    }

    // Comandos do instalador.
    // --quit: fecha a cópia aberta pelo mesmo caminho do atalho de pânico
    // (devolve barra e bordas), antes de atualizar ou desinstalar.
    if (argc >= 2 && qstrcmp(argv[1], "--quit") == 0) {
        const HWND hotkeys = FindWindowExW(HWND_MESSAGE, nullptr, L"TamashiHotkeys", nullptr);
        if (hotkeys) {
            DWORD pid = 0;
            GetWindowThreadProcessId(hotkeys, &pid);
            PostMessageW(hotkeys, WM_HOTKEY, 2, 0);
            if (HANDLE p = OpenProcess(SYNCHRONIZE, FALSE, pid)) {
                WaitForSingleObject(p, 5000);
                CloseHandle(p);
            }
        }
        return 0;
    }
    // --pin <caminho>: "Fixar no Tamashi" do Explorer. Com o Tamashi aberto,
    // manda o caminho para ele (fixa ou desafixa na bolha da esquerda);
    // fechado, só grava na config.
    if (argc >= 3 && qstrcmp(argv[1], "--pin") == 0) {
        // O caminho em UTF-16 (argv vem na página de código do sistema).
        int wargc = 0;
        LPWSTR *wargv = CommandLineToArgvW(GetCommandLineW(), &wargc);
        const QString path = wargv && wargc >= 3 ? QString::fromWCharArray(wargv[2]) : QString::fromLocal8Bit(argv[2]);
        LocalFree(wargv);
        if (const HWND hotkeys = FindWindowExW(HWND_MESSAGE, nullptr, L"TamashiHotkeys", nullptr)) {
            const std::wstring w = path.toStdWString();
            COPYDATASTRUCT data{kPinMessage, DWORD((w.size() + 1) * sizeof(wchar_t)), const_cast<wchar_t *>(w.c_str())};
            DWORD_PTR result = 0;
            SendMessageTimeoutW(hotkeys, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG, 3000, &result);
            return 0;
        }
        QCoreApplication app(argc, argv);
        QCoreApplication::setOrganizationName(QStringLiteral("Tamashi"));
        QCoreApplication::setApplicationName(QStringLiteral("Tamashi"));
        Config config(nullptr);
        Pins::toggle(path);
        return 0;
    }
    // --claude-hooks off [settings.json]: o desinstalador tira os hooks do Tamashi do
    // ~/.claude/settings.json (senão o Claude roda um exe que não existe mais). Arquivo
    // ilegível não é tocado (código 1). O caminho opcional é para testar sem o arquivo real.
    if (argc >= 3 && qstrcmp(argv[1], "--claude-hooks") == 0) {
        if (qstrcmp(argv[2], "off") != 0)
            return 1;
        QCoreApplication app(argc, argv);
        const QString path = argc >= 4 ? QString::fromLocal8Bit(argv[3])
                                       : QDir::homePath() + QStringLiteral("/.claude/settings.json");
        const claude::RemoveResult r = claude::removeHooksFile(path);
        return r == claude::RemoveResult::Removed || r == claude::RemoveResult::Unchanged ? 0 : 1;
    }
    // --autostart on|off: liga ou desliga o Iniciar com o Windows.
    if (argc >= 3 && qstrcmp(argv[1], "--autostart") == 0) {
        QCoreApplication app(argc, argv);
        return autostart::setEnabled(qstrcmp(argv[2], "on") == 0) ? 0 : 1;
    }

    // --admin-mode on|off <login 0|1> <pid>: modo administrador (Config >
    // Sistema), numa cópia elevada. Grava a tarefa agendada no nível pedido;
    // ligando, fecha a cópia <pid> e sobe o Tamashi pela tarefa (elevado).
    if (argc >= 5 && qstrcmp(argv[1], "--admin-mode") == 0) {
        QCoreApplication app(argc, argv);
        QCoreApplication::setOrganizationName(QStringLiteral("Tamashi"));
        QCoreApplication::setApplicationName(QStringLiteral("Tamashi"));
        diag::installLog();
        const bool on = qstrcmp(argv[2], "on") == 0;
        const bool logon = qstrcmp(argv[3], "1") == 0;
        qInfo() << "modo administrador:" << (on ? "ligando" : "desligando") << "login" << logon
                << "elevado" << launch::isElevated();
        const bool ok = on || logon ? autostart::write(logon, on) : autostart::remove();
        qInfo() << "modo administrador: tarefa" << (ok ? "gravada" : "falhou");
        if (!ok || !on)
            return ok ? 0 : 1;
        if (const HWND hotkeys = FindWindowExW(HWND_MESSAGE, nullptr, L"TamashiHotkeys", nullptr))
            PostMessageW(hotkeys, WM_HOTKEY, 2, 0);
        if (HANDLE old = OpenProcess(SYNCHRONIZE, FALSE, DWORD(strtoul(argv[4], nullptr, 10)))) {
            const DWORD waited = WaitForSingleObject(old, 15000);
            CloseHandle(old);
            qInfo() << "modo administrador: cópia antiga" << (waited == WAIT_OBJECT_0 ? "fechou" : "não fechou");
        }
        const bool ran = autostart::run();
        qInfo() << "modo administrador: subindo pela tarefa" << (ran ? "ok" : "falhou");
        return ran ? 0 : 1;
    }

    // --after <pid>: reinício pela Config. Espera a cópia antiga terminar de
    // devolver a barra e soltar o mutex, e segue a subida normal.
    if (argc >= 3 && qstrcmp(argv[1], "--after") == 0) {
        if (HANDLE old = OpenProcess(SYNCHRONIZE, FALSE, DWORD(strtoul(argv[2], nullptr, 10)))) {
            WaitForSingleObject(old, 15000);
            CloseHandle(old);
        }
    }

    // tamashi://entrar?codigo=...: o navegador devolvendo o login do site.
    // Com o Tamashi aberto, entrega para ele; fechado, sobe e entra.
    QString loginUrl;
    {
        int wargc = 0;
        LPWSTR *wargv = CommandLineToArgvW(GetCommandLineW(), &wargc);
        if (wargv && wargc >= 2 && QString::fromWCharArray(wargv[1]).startsWith(QLatin1String("tamashi://"), Qt::CaseInsensitive))
            loginUrl = QString::fromWCharArray(wargv[1]);
        LocalFree(wargv);
    }
    if (!loginUrl.isEmpty()) {
        if (const HWND hotkeys = FindWindowExW(HWND_MESSAGE, nullptr, L"TamashiHotkeys", nullptr)) {
            const std::wstring w = loginUrl.toStdWString();
            COPYDATASTRUCT data{kLoginMessage, DWORD((w.size() + 1) * sizeof(wchar_t)), const_cast<wchar_t *>(w.c_str())};
            DWORD_PTR result = 0;
            SendMessageTimeoutW(hotkeys, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG, 3000, &result);
            return 0;
        }
    }

    // --open-config ["Grupo · Item"]: com o Tamashi aberto, entrega para ele
    // (aberto pela tarefa do modo administrador, ele não veria o argumento);
    // fechado, sobe e a ilha abre a Config (IslandWindow lê o argumento).
    if (argc >= 2 && qstrcmp(argv[1], "--open-config") == 0) {
        if (const HWND hotkeys = FindWindowExW(HWND_MESSAGE, nullptr, L"TamashiHotkeys", nullptr)) {
            std::wstring w;
            int wargc = 0;
            LPWSTR *wargv = CommandLineToArgvW(GetCommandLineW(), &wargc);
            if (wargv && wargc >= 3)
                w = wargv[2];
            LocalFree(wargv);
            COPYDATASTRUCT data{kConfigMessage, DWORD((w.size() + 1) * sizeof(wchar_t)), const_cast<wchar_t *>(w.c_str())};
            DWORD_PTR result = 0;
            SendMessageTimeoutW(hotkeys, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG, 3000, &result);
            return 0;
        }
    }

    // --preset <id | arquivo.tamashi-preset>: com o Tamashi aberto, aplica o preset ou importa
    // o arquivo nele.
    if (argc >= 3 && qstrcmp(argv[1], "--preset") == 0) {
        if (const HWND hotkeys = FindWindowExW(HWND_MESSAGE, nullptr, L"TamashiHotkeys", nullptr)) {
            std::wstring w;
            int wargc = 0;
            LPWSTR *wargv = CommandLineToArgvW(GetCommandLineW(), &wargc);
            if (wargv && wargc >= 3)
                w = wargv[2];
            LocalFree(wargv);
            COPYDATASTRUCT data{kPresetMessage, DWORD((w.size() + 1) * sizeof(wchar_t)), const_cast<wchar_t *>(w.c_str())};
            DWORD_PTR result = 0;
            SendMessageTimeoutW(hotkeys, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data), SMTO_ABORTIFHUNG, 3000, &result);
        }
        return 0;
    }

    // Duas instâncias brigariam pela barra e pelas AppBars.
    HANDLE single = CreateMutexW(nullptr, TRUE, L"Local\\TamashiShell");
    if (GetLastError() == ERROR_ALREADY_EXISTS)
        return 0;

    // Modo administrador ligado, mas esta cópia subiu comum (atalho do
    // Iniciar, depois de uma atualização): passa a vez para a tarefa, que
    // sobe elevada sem perguntar. Só se a tarefa abre este mesmo exe.
    if (!launch::isElevated()) {
        const autostart::Task task = autostart::query();
        if (task.admin && task.sameExe) {
            CloseHandle(single);
            if (autostart::run())
                return 0;
            single = CreateMutexW(nullptr, TRUE, L"Local\\TamashiShell");
        }
    }

    // Na subida (logon) disputa CPU com tudo que inicia junto; prioridade
    // acima do normal até a moldura estar de pé, depois volta ao normal.
    SetPriorityClass(GetCurrentProcess(), ABOVE_NORMAL_PRIORITY_CLASS);

    QQuickWindow::setDefaultAlphaBuffer(true);
    QGuiApplication app(argc, argv);
    QCoreApplication::setOrganizationName(QStringLiteral("Tamashi"));
    QCoreApplication::setApplicationName(QStringLiteral("Tamashi"));
    // Elevado (modo administrador): links e pastas abrem como o usuário comum.
    launch::installUrlHandlers();

    // Log em arquivo e crash anotado em disco (vale offline); o vigia monta o
    // relatório. Sobrou um crash sem relatório (vigia morto junto): monta aqui.
    diag::installLog();
    diag::installCrashHandler();
    diag::collectCrash(0, 0, QDateTime::currentMSecsSinceEpoch());
    diag::Uploader uploader;
    uploader.start();

    Config config(nullptr);
    // Antes do resto: os textos montados em C++ já saem no idioma escolhido.
    Language language(nullptr);
    Shell shell(nullptr);
    Docks docks(nullptr);
    Presets presets(nullptr);
    TrayHost tray(nullptr);
    MediaService media(nullptr);
    NotificationService notifications(nullptr);
    Pins pins(nullptr);
    ClaudeSessions claudeSessions(nullptr);
    Account account(nullptr);
    Notes notes(nullptr);
    if (!loginUrl.isEmpty())
        QMetaObject::invokeMethod(&account, [&account, loginUrl] { account.handleUrl(loginUrl); }, Qt::QueuedConnection);
    spawnWatchdog();

    QQmlApplicationEngine engine;
    language.setEngine(&engine);
    engine.addImageProvider(QStringLiteral("appicon"), new AppIconProvider);
    engine.addImageProvider(QStringLiteral("trayicon"), new TrayIconProvider);
    engine.addImageProvider(QStringLiteral("mediacover"), new MediaCoverProvider);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    QObject::connect(&app, &QCoreApplication::aboutToQuit, &shell, &Shell::restoreSystem);
    engine.loadFromModule("Tamashi", "Main");

    QTimer::singleShot(15000, [] { SetPriorityClass(GetCurrentProcess(), NORMAL_PRIORITY_CLASS); });

    // Memória no log a cada 15 min: dá para ver se ela sobe com o tempo.
    QTimer memoryLog;
    memoryLog.callOnTimeout([] {
        PROCESS_MEMORY_COUNTERS_EX m{};
        m.cb = sizeof(m);
        if (K32GetProcessMemoryInfo(GetCurrentProcess(), reinterpret_cast<PROCESS_MEMORY_COUNTERS *>(&m), sizeof(m)))
            qInfo().noquote() << "memória:" << m.PrivateUsage / (1024 * 1024) << "MB privada,"
                              << m.WorkingSetSize / (1024 * 1024) << "MB em uso";
    });
    memoryLog.start(15 * 60 * 1000);

    const int code = app.exec();
    CloseHandle(single);
    return code;
}
