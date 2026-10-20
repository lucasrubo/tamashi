#include "autostart.h"

#include <QCoreApplication>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QTemporaryDir>

#include <windows.h>

namespace {

const QString kTaskName = QStringLiteral("Tamashi");

int schtasks(const QStringList &args)
{
    QProcess p;
    p.setProcessChannelMode(QProcess::MergedChannels);
    p.start(QStringLiteral("schtasks.exe"), args);
    // Nada de pergunta no console (senha): sem entrada, ele falha na hora.
    p.closeWriteChannel();
    if (!p.waitForFinished(8000)) {
        p.kill();
        qWarning() << "autostart: schtasks não respondeu" << args.value(0);
        return -1;
    }
    if (p.exitCode() != 0)
        qWarning().noquote() << "autostart: schtasks" << args.value(0) << "saiu" << p.exitCode()
                             << QString::fromLocal8Bit(p.readAll()).trimmed();
    return p.exitCode();
}

// Caminho deste exe pelo Windows: a subida consulta a tarefa antes de
// existir o QGuiApplication, e aí o applicationFilePath() vem vazio (e todo
// exe parecia ser o da tarefa).
QString exePath()
{
    wchar_t buf[MAX_PATH * 2];
    const DWORD n = GetModuleFileNameW(nullptr, buf, DWORD(std::size(buf)));
    return QDir::toNativeSeparators(QString::fromWCharArray(buf, int(n)));
}

QString escapeXml(QString s)
{
    return s.replace(u'&', QStringLiteral("&amp;")).replace(u'<', QStringLiteral("&lt;")).replace(u'>', QStringLiteral("&gt;"));
}

} // namespace

namespace autostart {

Task query()
{
    Task t;
    QProcess p;
    p.start(QStringLiteral("schtasks.exe"), {QStringLiteral("/query"), QStringLiteral("/tn"), kTaskName, QStringLiteral("/xml")});
    if (!p.waitForFinished(5000) || p.exitCode() != 0)
        return t;
    // O XML sai na página de código do console; só procura as marcas.
    const QByteArray xml = p.readAllStandardOutput();
    t.exists = true;
    t.logon = xml.contains("<LogonTrigger");
    t.admin = xml.contains("HighestAvailable");
    const QString exe = exePath();
    t.sameExe = !exe.isEmpty() && QString::fromLocal8Bit(xml).contains(exe, Qt::CaseInsensitive);
    return t;
}

bool isEnabled()
{
    return query().logon;
}

bool setEnabled(bool on)
{
    const Task t = query();
    if (!on && !t.admin)
        return remove();
    return write(on, t.admin);
}

bool remove()
{
    return schtasks({QStringLiteral("/delete"), QStringLiteral("/tn"), kTaskName, QStringLiteral("/f")}) == 0;
}

bool run()
{
    return schtasks({QStringLiteral("/run"), QStringLiteral("/tn"), kTaskName}) == 0;
}

bool write(bool logon, bool admin)
{
    const QString user = qEnvironmentVariable("USERDOMAIN") + u'\\' + qEnvironmentVariable("USERNAME");
    const QString exe = exePath();
    // Gatilho de logon só deste usuário; prioridade 2 = acima do normal (o
    // padrão das tarefas, 7, é abaixo do normal e atrasaria a subida).
    const QString triggers = logon
        ? QStringLiteral("<Triggers><LogonTrigger><Enabled>true</Enabled><UserId>%1</UserId></LogonTrigger></Triggers>")
              .arg(escapeXml(user))
        : QStringLiteral("<Triggers/>");
    const QString xml = QStringLiteral(
        "<?xml version=\"1.0\" encoding=\"UTF-16\"?>\n"
        "<Task version=\"1.2\" xmlns=\"http://schemas.microsoft.com/windows/2004/02/mit/task\">\n"
        "  %3\n"
        "  <Principals><Principal id=\"Author\"><UserId>%1</UserId><LogonType>InteractiveToken</LogonType>"
        "<RunLevel>%4</RunLevel></Principal></Principals>\n"
        "  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>"
        "<DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>"
        "<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>"
        "<AllowStartOnDemand>true</AllowStartOnDemand>"
        "<ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Priority>2</Priority></Settings>\n"
        "  <Actions Context=\"Author\"><Exec><Command>%2</Command></Exec></Actions>\n"
        "</Task>\n").arg(escapeXml(user), escapeXml(exe), triggers,
                         admin ? QStringLiteral("HighestAvailable") : QStringLiteral("LeastPrivilege"));

    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("tamashi-task.xml"));
    QFile f(path);
    if (!dir.isValid() || !f.open(QIODevice::WriteOnly))
        return false;
    // O schtasks lê o XML em UTF-16 com BOM.
    f.write("\xFF\xFE");
    f.write(reinterpret_cast<const char *>(xml.utf16()), xml.size() * 2);
    f.close();

    const int code = schtasks({QStringLiteral("/create"), QStringLiteral("/tn"), kTaskName,
                               QStringLiteral("/xml"), QDir::toNativeSeparators(path), QStringLiteral("/f")});
    if (code != 0)
        qWarning() << "autostart: schtasks falhou" << code;
    return code == 0;
}

} // namespace autostart
