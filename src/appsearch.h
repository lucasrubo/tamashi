#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

// Pesquisa da ilha: janelas abertas, apps instalados, páginas das Configurações (a mesma lista de
// "Todos os apps" do Iniciar), arquivos do índice do Windows Search, conta de
// calculadora e pesquisa na web. Sem texto, lista as janelas abertas e o
// que foi aberto por aqui há pouco (Recentes).
class AppSearch : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Search)
    QML_SINGLETON
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    enum Role { NameRole = Qt::UserRole + 1, KindRole, IconRole, DetailRole, RecentRole };

    explicit AppSearch(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString query() const { return m_query; }
    void setQuery(const QString &query);
    int count() const { return int(m_results.size()); }

    // Relê a lista de apps se estiver velha (chamado ao abrir a aba).
    Q_INVOKABLE void refreshIndex();
    Q_INVOKABLE bool launch(int row);
    // Tira um item dos Recentes (Delete ou o × na linha).
    Q_INVOKABLE void forget(int row);

signals:
    void queryChanged();
    void countChanged();

private:
    struct App {
        QString name;
        QString lower;
        QString parsingName; // AUMID ou caminho, relativo a shell:AppsFolder
    };
    struct Result {
        QString kind; // "window" | "app" | "setting" | "file" | "calc" | "web"
        QString name;
        QString detail;
        QString target;
        bool recent = false;
    };

    void buildIndex();
    static QList<App> collectApps();
    void search();
    void queryFiles();
    void compose();
    void loadRecent();
    void saveRecent() const;
    void remember(const Result &r);
    bool isRecent(const QString &kind, const QString &target) const;

    QList<App> m_apps;
    QDateTime m_indexedAt;
    bool m_indexing = false;
    QString m_query;
    QList<Result> m_windows;
    QList<Result> m_settings;
    QList<Result> m_local; // calculadora + apps
    QList<Result> m_files;
    // Abertos pela Pesquisa, do mais novo ao mais velho (salvos no QSettings).
    QList<Result> m_recent;
    QList<Result> m_results;
    QTimer m_fileDebounce;
    quint64 m_generation = 0;
};
