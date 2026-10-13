#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QImage>
#include <QMutex>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

#include <windows.h>

class QQmlEngine;
class QJSEngine;

// Host de bandeja: uma janela Shell_TrayWnd própria, acima da do Explorer,
// recebe os ícones que os apps registram com Shell_NotifyIcon (Discord,
// Steam...). Tudo é repassado ao Explorer também, então sair do Tamashi não
// perde ícone nenhum; mensagens que não são de ícone (AppBars) vão direto
// para ele.
class TrayHost : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Tray)
    QML_SINGLETON
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    enum Role { KeyRole = Qt::UserRole + 1, TipRole, IconRole, HiddenRole };

    // Sem construtor padrão: criado no main (precisa existir antes de
    // qualquer aba abrir) e entregue ao QML por create().
    explicit TrayHost(QObject *parent);
    ~TrayHost() override;

    static TrayHost *instance() { return s_instance; }
    static TrayHost *create(QQmlEngine *, QJSEngine *);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return int(m_icons.size()); }

    // button: "left" | "right" | "double"
    Q_INVOKABLE void click(const QString &key, const QString &button);
    // Central de notificações (Win+N) e configurações rápidas (Win+A).
    Q_INVOKABLE void openNotifications();
    Q_INVOKABLE void openQuickSettings();

    // Usado pelo provedor de imagens (outra thread).
    QImage image(const QString &key) const;

    LRESULT handleCopyData(HWND from, const COPYDATASTRUCT *cds);

signals:
    void countChanged();

private:
    struct Icon {
        QString key;
        HWND owner = nullptr;
        UINT uid = 0;
        UINT callback = 0;
        UINT version = 0;
        QString tip;
        int rev = 0;
        bool hidden = false;
    };

    bool handleNotify(DWORD message, const void *nid, DWORD size);
    int indexOf(const QString &key) const;
    void raiseAboveExplorer();
    void pruneDeadOwners();

    static TrayHost *s_instance;
    HWND m_window = nullptr;
    QList<Icon> m_icons;
    mutable QMutex m_imagesLock;
    QHash<QString, QImage> m_images;
    QTimer m_maintenance;
};
