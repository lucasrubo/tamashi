#pragma once

#include <QObject>
#include <QTranslator>
#include <QtQml/qqmlregistration.h>

class QQmlEngine;
class QJSEngine;

// Idioma da interface (shell.json "language": "pt-BR" | "en"). O texto do
// código já é o português; o inglês vem do i18n/tamashi_en.ts compilado no
// exe. Trocar recarrega o tradutor e reavalia todo qsTr do QML na hora.
class Language : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // "pt-BR" ou "en".
    Q_PROPERTY(QString current READ current NOTIFY changed)
    // Nome do locale para Qt.locale() (datas): "pt_BR" ou "en_US".
    Q_PROPERTY(QString locale READ locale NOTIFY changed)

public:
    // Sem construtor padrão: o QML usa create() e não cria uma segunda instância.
    explicit Language(QObject *parent);

    static Language *create(QQmlEngine *, QJSEngine *);

    QString current() const { return m_current; }
    QString locale() const;

    // Motor do QML que é retraduzido na troca (setado depois de criado).
    void setEngine(QQmlEngine *engine) { m_engine = engine; }

signals:
    void changed();

private:
    void apply();

    static Language *s_instance;
    QString m_current;
    QTranslator m_translator;
    bool m_installed = false;
    QQmlEngine *m_engine = nullptr;
};
