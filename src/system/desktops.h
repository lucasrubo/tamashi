#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QtQml/qqmlregistration.h>

#include <thread>

class QQmlEngine;
class QJSEngine;

// Áreas de trabalho virtuais do Windows. Sem API pública estável: a lista
// e a atual vêm do registro do Explorer (vigiado numa thread), e trocar ou
// criar é pelos atalhos do próprio Windows (Ctrl+Win+Setas, Ctrl+Win+D).
class Desktops : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ id, name, number, icons, apps }], na ordem do Windows; sem nome,
    // "Área N". icons: ícones dos primeiros apps abertos nela; apps: quantos.
    Q_PROPERTY(QVariantList list READ list NOTIFY changed)
    // Índice da atual na lista (-1 sem dados).
    Q_PROPERTY(int current READ current NOTIFY changed)
    Q_PROPERTY(int count READ count NOTIFY changed)

public:
    // Sem construtor padrão: o QML usa create() e não cria uma segunda instância.
    explicit Desktops(QObject *parent);
    ~Desktops() override;

    static Desktops *create(QQmlEngine *, QJSEngine *);

    QVariantList list() const { return m_list; }
    int current() const { return m_current; }
    int count() const { return m_list.size(); }

    // Vai para a área `index` (Ctrl+Win+Seta a diferença de vezes).
    Q_INVOKABLE void switchTo(int index);
    // Cria uma área nova e vai para ela (Ctrl+Win+D).
    Q_INVOKABLE void add();
    // Fecha a área `index` (Ctrl+Win+F4 nela); os apps dela vão para a
    // vizinha, como no Windows. Fechando outra que não a atual, volta para
    // a atual no fim.
    Q_INVOKABLE void remove(int index);

signals:
    void changed();

private:
    void refresh();
    void watch();

    static Desktops *s_instance;
    QVariantList m_list;
    int m_current = -1;
    // O registro muda em rajadas (lista, atual, nomes): junta numa leitura.
    QTimer m_debounce;
    // O aviso do registro nem sempre chega (cópia virtualizada, Explorer
    // reiniciando): confere de tempos em tempos também.
    QTimer m_poll;
    std::thread m_thread;
    void *m_stop = nullptr;
    // IVirtualDesktopManager (em que área cada janela está).
    void *m_manager = nullptr;
};
