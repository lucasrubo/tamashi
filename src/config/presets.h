#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// WM_COPYDATA de tamashi.exe --preset <id | arquivo.tamashi-preset> para a cópia aberta.
constexpr unsigned long kPresetMessage = 0x54505231; // "TPR1"

class QQmlEngine;
class QJSEngine;

// Presets: o jeito de usar o Tamashi (onde mora cada widget, docks, ilha, aparência) guardado
// com nome. Os de fábrica vêm em config/presets.json; os do usuário (e as edições dos de
// fábrica) em presets.json na pasta do usuário. Aplicar troca a config na hora, sem levar o
// que é pessoal (presetcore). Desenho: docs/superpowers/specs/2026-10-28-presets-design.md.
class Presets : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    // [{ id, name, factory (vem de fábrica), edited (de fábrica, mexido) }]
    Q_PROPERTY(QVariantList list READ list NOTIFY changed)
    Q_PROPERTY(QString active READ active NOTIFY changed)
    // Um de fábrica foi apagado: dá para trazer de volta.
    Q_PROPERTY(bool factoryHidden READ factoryHidden NOTIFY changed)
    // A config mudou desde que o preset ativo foi aplicado ou salvo.
    Q_PROPERTY(bool dirty READ dirty NOTIFY dirtyChanged)

public:
    // Sem construtor padrão: o QML usa create() e não cria uma segunda instância.
    explicit Presets(QObject *parent);
    ~Presets() override;

    static Presets *instance() { return s_instance; }
    static Presets *create(QQmlEngine *, QJSEngine *);

    QVariantList list() const;
    QString active() const { return m_active; }
    bool factoryHidden() const;
    bool dirty() const { return m_dirty; }

    // Tudo que mexe na config roda no próximo giro do loop: o clique que pediu pode estar
    // num delegate que some com a troca (a borda e as docks se refazem).
    Q_INVOKABLE void apply(const QString &id);
    // Guarda a config atual como um preset novo e o deixa ativo; devolve o id.
    Q_INVOKABLE QString saveAs(const QString &name);
    // Troca o conteúdo do preset pela config atual.
    Q_INVOKABLE void overwrite(const QString &id);
    Q_INVOKABLE void rename(const QString &id, const QString &name);
    // Apaga; um de fábrica fica escondido (restoreFactory traz de volta).
    Q_INVOKABLE void remove(const QString &id);
    // Um de fábrica mexido volta ao original.
    Q_INVOKABLE void restore(const QString &id);
    // Traz de volta os de fábrica apagados.
    Q_INVOKABLE void restoreFactory();
    // Salvar como arquivo (.tamashi-preset) / abrir um arquivo e guardar como preset novo.
    Q_INVOKABLE void exportPreset(const QString &id);
    Q_INVOKABLE void importPreset();
    // Nome livre a partir de `base` ("Meu preset", "Meu preset 2"...).
    Q_INVOKABLE QString freeName(const QString &base) const;

    // Lê um arquivo de preset e guarda (abrir um .tamashi-preset pelo Explorer também cai aqui).
    // Devolve o nome do preset novo, ou vazio se o arquivo não é um preset.
    QString importFile(const QString &path);

signals:
    void changed();
    void dirtyChanged();
    // Para o aviso na ilha/Config.
    void imported(const QString &name);
    void exported(const QString &path);
    void failed(const QString &message);

private:
    struct Entry {
        QString id;
        QString name;
        QVariantMap shell;
        QVariantMap tokens;
        bool factory = false;
        bool edited = false;
    };
    QList<Entry> entries() const;
    int userIndex(const QString &id) const;
    QVariantMap userEntry(const Entry &e) const;
    void putUser(const Entry &e);
    void load();
    void save();
    void takeBaseline();
    void updateDirty();
    QByteArray current() const;

    static Presets *s_instance;
    QVariantList m_factory;
    QVariantList m_user;
    QString m_active;
    QByteArray m_baseline;
    bool m_dirty = false;
    // Depois de aplicar, as docks ainda normalizam e acomodam os painéis: o retrato espera.
    QTimer m_settle;
};
