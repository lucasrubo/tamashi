#include "autostart.h"

#include <QCoreApplication>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QProcess>
#include <QTemporaryDir>

namespace {

const QString kTaskName = QStringLiteral("Tamashi");

int schtasks(const QStringList &args)
{
    QProcess p;
    p.start(QStringLiteral("schtasks.exe"), args);
    if (!p.waitForFinished(5000))
        return -1;
    return p.exitCode();
}

QString escapeXml(QString s)
{
    return s.replace(u'&', QStringLiteral("&amp;")).replace(u'<', QStringLiteral("&lt;")).replace(u'>', QStringLiteral("&gt;"));
}

} // namespace

namespace autostart {

bool isEnabled()
{
    return schtasks({QStringLiteral("/query"), QStringLiteral("/tn"), kTaskName}) == 0;
}

bool setEnabled(bool on)
{
    if (!on)
        return schtasks({QStringLiteral("/delete"), QStringLiteral("/tn"), kTaskName, QStringLiteral("/f")}) == 0;

    const QString user = qEnvironmentVariable("USERDOMAIN") + u'\\' + qEnvironmentVariable("USERNAME");
    const QString exe = QDir::toNativeSeparators(QCoreApplication::applicationFilePath());
    // Gatilho de logon só deste usuário; prioridade 2 = acima do normal (o
    // padrão das tarefas, 7, é abaixo do normal e atrasaria a subida).
    const QString xml = QStringLiteral(
        "<?xml version=\"1.0\" encoding=\"UTF-16\"?>\n"
        "<Task version=\"1.2\" xmlns=\"http://schemas.microsoft.com/windows/2004/02/mit/task\">\n"
        "  <Triggers><LogonTrigger><Enabled>true</Enabled><UserId>%1</UserId></LogonTrigger></Triggers>\n"
        "  <Principals><Principal id=\"Author\"><UserId>%1</UserId><LogonType>InteractiveToken</LogonType>"
        "<RunLevel>LeastPrivilege</RunLevel></Principal></Principals>\n"
        "  <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>"
        "<DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>"
        "<StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>"
        "<ExecutionTimeLimit>PT0S</ExecutionTimeLimit><Priority>2</Priority></Settings>\n"
        "  <Actions Context=\"Author\"><Exec><Command>%2</Command></Exec></Actions>\n"
        "</Task>\n").arg(escapeXml(user), escapeXml(exe));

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
