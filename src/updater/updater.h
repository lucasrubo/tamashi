#pragma once

#include <QCryptographicHash>
#include <QFile>
#include <QObject>
#include <QPointer>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class QNetworkAccessManager;
class QNetworkReply;

// Atualização automática: consulta o último GitHub Release do repositório
// (TAMASHI_UPDATE_REPO, "dono/nome"), avisa na ilha e, quando o usuário aceita,
// baixa o Tamashi-Setup.exe, confere o SHA-256 e roda em modo silencioso. O
// instalador fecha esta cópia (--quit) e abre a nova.
//
// O hash vem do campo digest do arquivo no Release ("sha256:<hex>") ou, sem
// ele, do Tamashi-Setup.exe.sha256 publicado junto. Sem hash, não instala.
class Updater : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // "idle" (nada novo), "available", "downloading", "installing" ou "error".
    Q_PROPERTY(QString state READ state NOTIFY changed)
    Q_PROPERTY(QString currentVersion READ currentVersion CONSTANT)
    Q_PROPERTY(QString latestVersion READ latestVersion NOTIFY changed)
    Q_PROPERTY(QString notes READ notes NOTIFY changed)
    Q_PROPERTY(qreal progress READ progress NOTIFY changed)
    Q_PROPERTY(QString error READ error NOTIFY changed)
    // Para a Config: consultando agora, e se a última consulta achou nada novo.
    Q_PROPERTY(bool checking READ checking NOTIFY changed)
    Q_PROPERTY(bool upToDate READ upToDate NOTIFY changed)

public:
    explicit Updater(QObject *parent = nullptr);

    QString state() const { return m_state; }
    QString currentVersion() const;
    QString latestVersion() const { return m_version; }
    QString notes() const { return m_notes; }
    qreal progress() const { return m_progress; }
    QString error() const { return m_error; }
    bool checking() const { return m_checking; }
    bool upToDate() const { return m_upToDate; }

    Q_INVOKABLE void check();
    // Pela Config: mostra o resultado e traz de volta até versão dispensada.
    Q_INVOKABLE void checkNow();
    Q_INVOKABLE void install();
    // Esconde o aviso desta versão (volta quando sair outra).
    Q_INVOKABLE void dismiss();

signals:
    void changed();

private:
    void setState(const QString &state, const QString &error = {});
    void onCheckFinished(QNetworkReply *reply);
    void onDownloadFinished();
    void fetchHash();
    void startDownload();

    QNetworkAccessManager *m_net;
    QTimer m_timer;
    QPointer<QNetworkReply> m_download;
    QFile m_file;
    QCryptographicHash m_hash{QCryptographicHash::Sha256};

    QString m_state = QStringLiteral("idle");
    QString m_version;
    QString m_notes;
    QString m_url;
    QString m_hashUrl;
    QString m_sha256;
    QString m_dismissed;
    qreal m_progress = 0;
    QString m_error;
    bool m_checking = false;
    bool m_manual = false;
    // Primeira consulta depois de abrir: versão nova instala sozinha.
    bool m_forced = false;
    int m_startupTries = 0;
    bool m_upToDate = false;
};
