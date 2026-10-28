#include "presetcore.h"

#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStringList>
#include <QVariantList>

namespace presetcore {

namespace {

// Chaves de cima que o preset leva inteiras (as outras do recorte têm partes pessoais).
const QStringList kWhole{"tabs", "appearance", "mascot", "clock", "frame"};
const QString kShortcut = QStringLiteral("shortcut:");

QVariantMap merged(QVariantMap base, const QVariantMap &over)
{
    for (auto it = over.cbegin(); it != over.cend(); ++it) {
        if (it.value().typeId() == QMetaType::QVariantMap && base.value(it.key()).typeId() == QMetaType::QVariantMap)
            base.insert(it.key(), merged(base.value(it.key()).toMap(), it.value().toMap()));
        else
            base.insert(it.key(), it.value());
    }
    return base;
}

bool isWidgetBubble(const QVariant &b)
{
    return b.toMap().value("type").toString() == u"widget";
}

QStringList shortcutsOf(const QVariantMap &dock)
{
    QStringList out;
    for (const QVariant &w : dock.value("widgets").toList())
        if (w.toString().startsWith(kShortcut))
            out << w.toString();
    return out;
}

} // namespace

QVariantMap capture(const QVariantMap &user)
{
    QVariantMap out;
    for (const QString &key : kWhole)
        if (user.contains(key))
            out.insert(key, user.value(key));

    if (user.contains("widgets")) {
        QVariantMap w = user.value("widgets").toMap();
        w.remove("screens");
        out.insert("widgets", w);
    }

    if (user.contains("docks")) {
        QVariantMap docks = user.value("docks").toMap();
        if (docks.contains("list")) {
            QVariantList list;
            for (const QVariant &v : docks.value("list").toList()) {
                QVariantMap d = v.toMap();
                d.remove("pinned");
                d.remove("screen");
                QVariantList widgets;
                for (const QVariant &w : d.value("widgets").toList())
                    if (!w.toString().startsWith(kShortcut))
                        widgets << w;
                if (d.contains("widgets"))
                    d.insert("widgets", widgets);
                list << d;
            }
            docks.insert("list", list);
        }
        out.insert("docks", docks);
    }

    if (user.contains("island")) {
        QVariantMap island = user.value("island").toMap();
        QVariantMap bubbles = island.value("bubbles").toMap();
        if (bubbles.contains("left")) {
            QVariantList left;
            for (const QVariant &b : bubbles.value("left").toList())
                if (isWidgetBubble(b))
                    left << b;
            bubbles.insert("left", left);
            island.insert("bubbles", bubbles);
        }
        out.insert("island", island);
    }

    QVariantMap apps = user.value("apps").toMap();
    apps.remove("pinned");
    if (!apps.isEmpty())
        out.insert("apps", apps);

    const QVariantMap notifications = user.value("notifications").toMap();
    if (notifications.contains("enabled"))
        out.insert("notifications", QVariantMap{{"enabled", notifications.value("enabled")}});

    return out;
}

QVariantMap apply(const QVariantMap &user, const QVariantMap &presetShell)
{
    const QVariantMap preset = capture(presetShell);

    // O usuário sem nada do recorte; o que é pessoal dentro dele fica guardado para voltar.
    QVariantMap out = user;
    for (const QString &key : kWhole)
        out.remove(key);
    out.remove("docks");
    out.remove("island");

    QVariantMap widgets;
    if (user.value("widgets").toMap().contains("screens"))
        widgets.insert("screens", user.value("widgets").toMap().value("screens"));
    out.remove("widgets");
    if (!widgets.isEmpty())
        out.insert("widgets", widgets);

    QVariantMap apps;
    if (user.value("apps").toMap().contains("pinned"))
        apps.insert("pinned", user.value("apps").toMap().value("pinned"));
    out.remove("apps");
    if (!apps.isEmpty())
        out.insert("apps", apps);

    QVariantMap notifications = user.value("notifications").toMap();
    notifications.remove("enabled");
    out.remove("notifications");
    if (!notifications.isEmpty())
        out.insert("notifications", notifications);

    out = merged(out, preset);

    // Docks: as do usuário com o mesmo id ficam com os fixados, a tela e os atalhos; a das
    // janelas do preset herda os fixados da das janelas do usuário. Preset sem lista (só
    // "enabled") mantém as docks do usuário.
    const QVariantMap oldDocks = user.value("docks").toMap();
    const QVariantList oldList = oldDocks.value("list").toList();
    if (preset.contains("docks")) {
        QVariantMap docks = preset.value("docks").toMap();
        if (!docks.contains("list")) {
            if (oldDocks.contains("list"))
                docks.insert("list", oldList);
            if (oldDocks.contains("windowsDock"))
                docks.insert("windowsDock", oldDocks.value("windowsDock"));
        } else {
            const auto find = [&oldList](const QString &id) {
                for (const QVariant &v : oldList)
                    if (v.toMap().value("id").toString() == id)
                        return v.toMap();
                return QVariantMap();
            };
            QString oldWindows = oldDocks.value("windowsDock").toString();
            if (oldWindows.isEmpty() && !oldList.isEmpty())
                oldWindows = oldList.first().toMap().value("id").toString();
            QString newWindows = docks.value("windowsDock").toString();
            const QVariantList newList = docks.value("list").toList();
            if (newWindows.isEmpty() && !newList.isEmpty())
                newWindows = newList.first().toMap().value("id").toString();

            QVariantList list;
            for (const QVariant &v : newList) {
                QVariantMap d = v.toMap();
                const QString id = d.value("id").toString();
                QVariantMap old = find(id);
                if (!old.isEmpty()) {
                    if (old.contains("screen"))
                        d.insert("screen", old.value("screen"));
                    QVariantList widgets = d.value("widgets").toList();
                    for (const QString &s : shortcutsOf(old))
                        widgets << s;
                    if (!widgets.isEmpty())
                        d.insert("widgets", widgets);
                } else if (id == newWindows) {
                    old = find(oldWindows);
                }
                if (old.contains("pinned"))
                    d.insert("pinned", old.value("pinned"));
                list << d;
            }
            docks.insert("list", list);
        }
        out.insert("docks", docks);
    } else if (!oldDocks.isEmpty()) {
        // Preset sem docks: desligadas, mas a lista (com os fixados) fica para depois.
        QVariantMap docks = oldDocks;
        docks.insert("enabled", false);
        out.insert("docks", docks);
    }

    // Bolhas: as de widget vêm do preset, as outras (apps, arquivos) continuam depois delas.
    QVariantList personal;
    for (const QVariant &b : user.value("island").toMap().value("bubbles").toMap().value("left").toList())
        if (!isWidgetBubble(b))
            personal << b;
    if (!personal.isEmpty()) {
        QVariantMap island = out.value("island").toMap();
        QVariantMap bubbles = island.value("bubbles").toMap();
        bubbles.insert("left", bubbles.value("left").toList() + personal);
        island.insert("bubbles", bubbles);
        out.insert("island", island);
    }

    return out;
}

QByteArray canonical(const QVariantMap &shell, const QVariantMap &tokens)
{
    QJsonObject o;
    o.insert("shell", QJsonObject::fromVariantMap(shell));
    o.insert("tokens", QJsonObject::fromVariantMap(tokens));
    return QJsonDocument(o).toJson(QJsonDocument::Compact);
}

QString fileName(const QString &name)
{
    static const QRegularExpression bad(QStringLiteral("[<>:\"/\\\\|?*\\x00-\\x1f]"));
    QString s = QString(name).replace(bad, QStringLiteral(" ")).simplified();
    while (s.endsWith(u'.'))
        s.chop(1);
    return s.isEmpty() ? QStringLiteral("preset") : s.left(80);
}

} // namespace presetcore
