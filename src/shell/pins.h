#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// WM_COPYDATA do --pin para a cópia aberta (dwData).
constexpr unsigned long kPinMessage = 0x54504E31; // "TPN1"
// WM_COPYDATA de tamashi.exe --open-config ["Grupo · Item"] para a cópia aberta.
constexpr unsigned long kConfigMessage = 0x54434631; // "TCF1"

class QQmlEngine;
class QJSEngine;

// Itens fixados nas bolhas da esquerda da ilha (island.bubbles.left na
// config): {type: "app"|"folder"|"file"|"script"|"widget", target, name,
// interval}. Entram pelo "Fixar no Tamashi" do Explorer (--pin) ou pela
// Config; a ilha só lê a config e chama open().
class Pins : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // "Fixar no Tamashi" no botão direito do Explorer (HKCU, sem admin).
    Q_PROPERTY(bool explorerMenu READ explorerMenu WRITE setExplorerMenu NOTIFY explorerMenuChanged)

public:
    explicit Pins(QObject *parent);
    ~Pins() override;

    static Pins *instance() { return s_instance; }
    static Pins *create(QQmlEngine *, QJSEngine *);

    // Fixa o caminho (ou desafixa, se já estava). true = fixou.
    static bool toggle(const QString &path);
    // Chamado pela janela de mensagens quando outro tamashi.exe manda --pin.
    static void received(const QString &path);

    bool explorerMenu() const;
    void setExplorerMenu(bool on);

    // Ícone do arquivo ou app pelo provedor appicon.
    Q_INVOKABLE QString iconUrl(const QString &path) const;
    // Abre o item: app, pasta e arquivo pelo shell; script sem console.
    Q_INVOKABLE void open(const QVariantMap &entry);
    Q_INVOKABLE void remove(int index);
    Q_INVOKABLE void move(int from, int to);
    // Widget embutido: "cpu", "ram", "battery", "media".
    Q_INVOKABLE void addWidget(const QString &name);
    // Pelo menu dos apps da ilha: fixa (ou tira) um app já com o nome.
    Q_INVOKABLE bool has(const QString &target) const;
    Q_INVOKABLE void toggleTarget(const QString &target, const QString &name);
    // Widget de atalho da dock ("shortcut:<caminho em base64url>"): pickShortcut abre o
    // seletor de arquivo do Windows no giro seguinte do laço (nunca dentro do clique) e põe
    // o escolhido na dock; shortcut devolve {type, target, name, icon} ({} se não é atalho).
    Q_INVOKABLE void pickShortcut(const QString &dockId);
    Q_INVOKABLE QVariantMap shortcut(const QString &widgetId) const;

signals:
    // Fixou ou desafixou pelo Explorer: a ilha mostra numa linha.
    void pinned(const QString &name, bool added);
    void explorerMenuChanged();

private:
    static QVariantList list();
    static void save(const QVariantList &items);

    static Pins *s_instance;
};

// Saída de um script fixado com "interval": roda de tempos em tempos (só
// enquanto active) e guarda a primeira linha, para a dica da bolha.
class ScriptOutput : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QString command READ command WRITE setCommand NOTIFY commandChanged)
    Q_PROPERTY(int interval READ interval WRITE setInterval NOTIFY intervalChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QString output READ output NOTIFY outputChanged)

public:
    explicit ScriptOutput(QObject *parent = nullptr);
    ~ScriptOutput() override;

    QString command() const { return m_command; }
    void setCommand(const QString &command);
    int interval() const { return m_interval; }
    void setInterval(int seconds);
    bool active() const { return m_active; }
    void setActive(bool active);
    QString output() const { return m_output; }

signals:
    void commandChanged();
    void intervalChanged();
    void activeChanged();
    void outputChanged();

private:
    void update();
    void runNow();

    QString m_command;
    int m_interval = 0;
    bool m_active = false;
    QString m_output;
    QTimer m_timer;
    QTimer m_timeout;
    QProcess *m_process = nullptr;
};
