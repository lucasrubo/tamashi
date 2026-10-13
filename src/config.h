#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QTimer>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

// Lê config/tokens.json (visual e animação) e config/shell.json (comportamento)
// ao lado do exe e recarrega quando o arquivo muda.
class Config : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(QVariantMap tokens READ tokens NOTIFY changed)
    Q_PROPERTY(QVariantMap shell READ shell NOTIFY changed)

public:
    // Sem construtor padrão: o QML usa create() e não cria uma segunda instância.
    explicit Config(QObject *parent);
    ~Config() override;

    static Config *instance() { return s_instance; }
    static Config *create(QQmlEngine *, QJSEngine *);

    QVariantMap tokens() const { return m_tokens; }
    QVariantMap shell() const { return m_shell; }

    // Atalho para "frame.thickness" etc.
    QVariant token(const QString &path) const;

signals:
    void changed();

private:
    void reload();
    bool readJson(const QString &name, QVariantMap &out) const;

    static Config *s_instance;
    QString m_dir;
    QVariantMap m_tokens;
    QVariantMap m_shell;
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
};
