#pragma once

#include <QAbstractListModel>
#include <QDateTime>
#include <QtQml/qqmlregistration.h>

// Pesquisa da ilha: apps instalados (a mesma lista de "Todos os apps" do
// Iniciar), conta de calculadora e pesquisa na web.
class AppSearch : public QAbstractListModel
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Search)
    QML_SINGLETON
    Q_PROPERTY(QString query READ query WRITE setQuery NOTIFY queryChanged)
    Q_PROPERTY(int count READ count NOTIFY countChanged)

public:
    enum Role { NameRole = Qt::UserRole + 1, KindRole, IconRole, DetailRole };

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
        QString kind; // "app" | "calc" | "web"
        QString name;
        QString detail;
        QString target;
    };

    void buildIndex();
    void search();

    QList<App> m_apps;
    QDateTime m_indexedAt;
    QString m_query;
    QList<Result> m_results;
};
