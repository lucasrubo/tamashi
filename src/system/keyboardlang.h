#pragma once

#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

// Idioma e layout do teclado do app em primeiro plano, como no canto da
// barra do Windows ("POR" / "BR"). Clicar passa para o próximo layout.
class KeyboardLang : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // Idioma em três letras (POR, ENG...).
    Q_PROPERTY(QString language READ language NOTIFY changed)
    // País do layout (BR, US...).
    Q_PROPERTY(QString region READ region NOTIFY changed)
    // Nome completo do idioma, para a dica ("Português (Brasil)").
    Q_PROPERTY(QString displayName READ displayName NOTIFY changed)
    // Nome do layout como o Windows mostra ("Português (Brasil ABNT2)",
    // "Estados Unidos-Internacional") e uma versão curta ("ABNT2",
    // "Internacional"; sem nada conhecido, o país).
    Q_PROPERTY(QString layoutName READ layoutName NOTIFY changed)
    Q_PROPERTY(QString layoutShort READ layoutShort NOTIFY changed)
    // Mais de um layout instalado: dá para trocar.
    Q_PROPERTY(bool canSwitch READ canSwitch NOTIFY changed)

public:
    explicit KeyboardLang(QObject *parent = nullptr);

    QString language() const { return m_language; }
    QString region() const { return m_region; }
    QString displayName() const { return m_displayName; }
    QString layoutName() const { return m_layoutName; }
    QString layoutShort() const { return m_layoutShort; }
    bool canSwitch() const { return m_canSwitch; }

    // Próximo layout da lista, no app em primeiro plano (como Win+Espaço).
    Q_INVOKABLE void next();

signals:
    void changed();

private:
    void refresh();

    QTimer m_poll;
    quintptr m_hkl = 0;
    QString m_language;
    QString m_region;
    QString m_displayName;
    QString m_layoutName;
    QString m_layoutShort;
    bool m_canSwitch = false;
};
