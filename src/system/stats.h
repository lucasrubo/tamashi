#pragma once

#include <QObject>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

// Uso de CPU e memória e a bateria, para os widgets das bolhas da ilha.
// Só lê enquanto active (a cada 2 s); parado, não custa nada.
class SystemStats : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    // 0..1
    Q_PROPERTY(qreal cpu READ cpu NOTIFY changed)
    Q_PROPERTY(qreal ram READ ram NOTIFY changed)
    // 0..100; -1 = sem bateria (desktop).
    Q_PROPERTY(int battery READ battery NOTIFY changed)
    Q_PROPERTY(bool charging READ charging NOTIFY changed)

public:
    explicit SystemStats(QObject *parent = nullptr);

    bool active() const { return m_active; }
    void setActive(bool active);
    qreal cpu() const { return m_cpu; }
    qreal ram() const { return m_ram; }
    int battery() const { return m_battery; }
    bool charging() const { return m_charging; }

signals:
    void activeChanged();
    void changed();

private:
    void sample();

    bool m_active = false;
    qreal m_cpu = 0;
    qreal m_ram = 0;
    int m_battery = -1;
    bool m_charging = false;
    quint64 m_idle = 0;
    quint64 m_total = 0;
    QTimer m_timer;
};
