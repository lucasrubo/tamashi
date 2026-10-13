#include "config.h"

#include <QCoreApplication>
#include <QDebug>
#include <QFile>
#include <QJSEngine>
#include <QJsonDocument>
#include <QJsonObject>

Config *Config::s_instance = nullptr;

Config::Config(QObject *parent)
    : QObject(parent)
    , m_dir(QCoreApplication::applicationDirPath() + QStringLiteral("/config"))
{
    s_instance = this;

    // Editores costumam salvar trocando o arquivo; o debounce junta os eventos
    // e o reload volta a observar o caminho.
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(120);
    connect(&m_debounce, &QTimer::timeout, this, &Config::reload);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_debounce, qOverload<>(&QTimer::start));

    reload();
}

Config::~Config()
{
    if (s_instance == this)
        s_instance = nullptr;
}

Config *Config::create(QQmlEngine *, QJSEngine *)
{
    QJSEngine::setObjectOwnership(s_instance, QJSEngine::CppOwnership);
    return s_instance;
}

QVariant Config::token(const QString &path) const
{
    QVariant v = m_tokens;
    for (const QString &key : path.split(u'.'))
        v = v.toMap().value(key);
    return v;
}

bool Config::readJson(const QString &name, QVariantMap &out) const
{
    QFile f(m_dir + u'/' + name);
    if (!f.open(QIODevice::ReadOnly)) {
        qWarning() << "config: não abriu" << f.fileName();
        return false;
    }
    QJsonParseError err;
    const QJsonDocument doc = QJsonDocument::fromJson(f.readAll(), &err);
    if (err.error != QJsonParseError::NoError || !doc.isObject()) {
        // JSON quebrado no meio da edição: mantém o valor anterior
        qWarning() << "config:" << name << err.errorString() << "offset" << err.offset;
        return false;
    }
    out = doc.object().toVariantMap();
    return true;
}

void Config::reload()
{
    bool any = readJson(QStringLiteral("tokens.json"), m_tokens);
    any = readJson(QStringLiteral("shell.json"), m_shell) || any;

    for (const char *name : {"tokens.json", "shell.json"}) {
        const QString path = m_dir + u'/' + QLatin1StringView(name);
        if (QFile::exists(path) && !m_watcher.files().contains(path))
            m_watcher.addPath(path);
    }

    if (any)
        emit changed();
}
