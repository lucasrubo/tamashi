#include "language.h"

#include "config.h"

#include <QCoreApplication>
#include <QLocale>
#include <QQmlEngine>

Language *Language::s_instance = nullptr;

namespace {

// Nomes que também são chave (abas no shell.json, seções da Config): o QML
// guarda e compara o português e mostra qsTranslate("Names", nome). A lista
// só existe para o lupdate achar os textos.
[[maybe_unused]] const char *const kNames[] = {
    QT_TRANSLATE_NOOP("Names", "Aparência"),
    QT_TRANSLATE_NOOP("Names", "Funcionalidades"),
    QT_TRANSLATE_NOOP("Names", "Teclado"),
    QT_TRANSLATE_NOOP("Names", "Sistema"),
    QT_TRANSLATE_NOOP("Names", "Sobre"),
    QT_TRANSLATE_NOOP("Names", "Tema e cores"),
    QT_TRANSLATE_NOOP("Names", "Ilha"),
    QT_TRANSLATE_NOOP("Names", "Moldura"),
    QT_TRANSLATE_NOOP("Names", "Bolhas e som"),
    QT_TRANSLATE_NOOP("Names", "Bolhas e widgets"),
    QT_TRANSLATE_NOOP("Names", "Organizar widgets"),
    QT_TRANSLATE_NOOP("Names", "Telas"),
    QT_TRANSLATE_NOOP("Names", "Áreas de trabalho"),
    QT_TRANSLATE_NOOP("Names", "Notificações"),
    QT_TRANSLATE_NOOP("Names", "Notas"),
    QT_TRANSLATE_NOOP("Names", "Apps"),
    QT_TRANSLATE_NOOP("Names", "Pesquisa"),
    QT_TRANSLATE_NOOP("Names", "Controles"),
    QT_TRANSLATE_NOOP("Names", "Config"),
    QT_TRANSLATE_NOOP("Names", "Calendário"),
    QT_TRANSLATE_NOOP("Names", "Bandeja"),
    QT_TRANSLATE_NOOP("Names", "Energia"),
    QT_TRANSLATE_NOOP("Names", "Mídia"),
    QT_TRANSLATE_NOOP("Names", "Presets"),
    // Nome padrão da dock das janelas (dockcore::defaultDock), gravado na config.
    QT_TRANSLATE_NOOP("Names", "Janelas"),
};

} // namespace

Language::Language(QObject *parent)
    : QObject(parent)
{
    s_instance = this;
    apply();
    if (Config *config = Config::instance())
        connect(config, &Config::changed, this, &Language::apply);
}

Language *Language::create(QQmlEngine *, QJSEngine *)
{
    QQmlEngine::setObjectOwnership(s_instance, QQmlEngine::CppOwnership);
    return s_instance;
}

QString Language::locale() const
{
    return m_current == QLatin1String("en") ? QStringLiteral("en_US") : QStringLiteral("pt_BR");
}

void Language::apply()
{
    const QString wanted = Config::instance()
        ? Config::instance()->shell().value(QStringLiteral("language")).toString() : QString();
    const QString next = wanted == QLatin1String("en") ? QStringLiteral("en") : QStringLiteral("pt-BR");
    if (next == m_current)
        return;
    m_current = next;

    if (m_installed) {
        QCoreApplication::removeTranslator(&m_translator);
        m_installed = false;
    }
    if (m_current == QLatin1String("en") && m_translator.load(QStringLiteral(":/i18n/tamashi_en.qm")))
        m_installed = QCoreApplication::installTranslator(&m_translator);
    QLocale::setDefault(QLocale(locale()));
    if (m_engine)
        m_engine->retranslate();
    emit changed();
}
