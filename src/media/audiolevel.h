#pragma once

#include <QObject>
#include <QString>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

struct IMMDeviceEnumerator;
struct IAudioMeterInformation;

// Volume do que sai na saída de áudio padrão (o pico, como o medidor do
// mixer do Windows), para a bolha da pílula reagir ao som. Só lê enquanto
// active: parada, não custa nada.
class AudioLevel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(qreal level READ level NOTIFY levelChanged)

public:
    explicit AudioLevel(QObject *parent = nullptr);
    ~AudioLevel() override;

    bool active() const { return m_active; }
    void setActive(bool active);
    qreal level() const { return m_level; }

signals:
    void activeChanged();
    void levelChanged();

private:
    void open();
    void close();
    void sample();
    QString defaultId() const;

    QTimer m_timer;
    bool m_active = false;
    qreal m_level = 0;
    int m_ticks = 0;
    QString m_deviceId;
    IMMDeviceEnumerator *m_enumerator = nullptr;
    IAudioMeterInformation *m_meter = nullptr;
};
