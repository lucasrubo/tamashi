#pragma once

#include <QObject>
#include <QtQml/qqmlregistration.h>

// Aba Energia: bloquear, suspender, sair, reiniciar e desligar.
class Power : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit Power(QObject *parent = nullptr);

    Q_INVOKABLE void lock();
    Q_INVOKABLE void sleep();
    Q_INVOKABLE void signOut();
    Q_INVOKABLE void restart();
    Q_INVOKABLE void shutdown();
};
