// Testes do núcleo dos presets (só QtCore).
#include "config/presetcore.h"

#include <QCoreApplication>
#include <QVariantList>

#include <cstdio>

static int failures = 0;
#define CHECK(cond) do { if (!(cond)) { ++failures; std::fprintf(stderr, "FALHOU %s:%d: %s\n", __FILE__, __LINE__, #cond); } } while (0)

using namespace presetcore;

static QVariantMap pin(const QString &exe)
{
    return {{"aumid", ""}, {"exe", exe}, {"name", "App"}};
}

// Um shell.json de usuário com um pouco de tudo: recorte e pessoal.
static QVariantMap userShell()
{
    return {
        {"language", "en"},
        {"hotkeys", QVariantMap{{"winKey", "start"}}},
        {"tray", QVariantMap{{"order", QVariantList{"a", "b"}}}},
        {"tabs", QVariantList{"Apps", "Notas"}},
        {"clock", QVariantMap{{"seconds", true}}},
        {"widgets", QVariantMap{{"corners", QVariantMap{{"right", QVariantList{"notes"}}}},
                                {"screens", QVariantMap{{"notes", "\\\\.\\DISPLAY2"}}}}},
        {"apps", QVariantMap{{"layout", "grid"}, {"pinned", QVariantList{pin("x.exe")}}}},
        {"notifications", QVariantMap{{"enabled", false}, {"volume", 40}}},
        {"island", QVariantMap{{"position", "left"},
                               {"bubbles", QVariantMap{{"left", QVariantList{
                                   QVariantMap{{"type", "widget"}, {"target", "cpu"}},
                                   QVariantMap{{"type", "app"}, {"target", "C:/a.exe"}}}}}}}},
        {"docks", QVariantMap{{"enabled", true}, {"windowsDock", "main"},
                              {"list", QVariantList{QVariantMap{
                                  {"id", "main"}, {"edge", "left"}, {"screen", "\\\\.\\DISPLAY1"},
                                  {"pinned", QVariantList{pin("code.exe")}},
                                  {"widgets", QVariantList{"media", "shortcut:abc"}}}}}}},
    };
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    // capture: só o recorte, sem o pessoal
    {
        const QVariantMap p = capture(userShell());
        CHECK(!p.contains("language"));
        CHECK(!p.contains("hotkeys"));
        CHECK(!p.contains("tray"));
        CHECK(p.value("tabs").toList().size() == 2);
        CHECK(p.value("clock").toMap().value("seconds") == true);
        CHECK(p.value("widgets").toMap().contains("corners"));
        CHECK(!p.value("widgets").toMap().contains("screens"));
        CHECK(p.value("apps").toMap().value("layout") == "grid");
        CHECK(!p.value("apps").toMap().contains("pinned"));
        CHECK(p.value("notifications").toMap() == (QVariantMap{{"enabled", false}}));
        const QVariantList left = p.value("island").toMap().value("bubbles").toMap().value("left").toList();
        CHECK(left.size() == 1 && left.first().toMap().value("target") == "cpu");
        const QVariantMap dock = p.value("docks").toMap().value("list").toList().first().toMap();
        CHECK(dock.value("edge") == "left");
        CHECK(!dock.contains("pinned"));
        CHECK(!dock.contains("screen"));
        CHECK(dock.value("widgets").toList() == QVariantList{"media"});
    }

    // apply: o preset troca o recorte, o pessoal fica
    {
        const QVariantMap preset{
            {"tabs", QVariantList{"Pesquisa"}},
            {"widgets", QVariantMap{{"off", QVariantList{"media"}}}},
            {"island", QVariantMap{{"position", "top"}}},
            {"docks", QVariantMap{{"enabled", true}, {"windowsDock", "main"},
                                  {"list", QVariantList{QVariantMap{{"id", "main"}, {"edge", "bottom"},
                                                                    {"widgets", QVariantList{"presets"}}},
                                                        QVariantMap{{"id", "d2"}, {"edge", "top"}}}}}},
        };
        const QVariantMap out = apply(userShell(), preset);
        CHECK(out.value("language") == "en");
        CHECK(out.value("tray").toMap().value("order").toList().size() == 2);
        CHECK(out.value("tabs").toList() == QVariantList{"Pesquisa"});
        // o que o preset não diz volta ao padrão (some do usuário)
        CHECK(!out.contains("clock"));
        CHECK(!out.value("widgets").toMap().contains("corners"));
        CHECK(out.value("widgets").toMap().value("off").toList() == QVariantList{"media"});
        CHECK(out.value("widgets").toMap().contains("screens"));
        CHECK(out.value("apps").toMap() == (QVariantMap{{"pinned", QVariantList{pin("x.exe")}}}));
        CHECK(out.value("notifications").toMap() == (QVariantMap{{"volume", 40}}));
        CHECK(out.value("island").toMap().value("position") == "top");
        const QVariantList left = out.value("island").toMap().value("bubbles").toMap().value("left").toList();
        CHECK(left.size() == 1 && left.first().toMap().value("type") == "app");
        const QVariantList list = out.value("docks").toMap().value("list").toList();
        CHECK(list.size() == 2);
        const QVariantMap main = list.at(0).toMap();
        CHECK(main.value("edge") == "bottom");
        CHECK(main.value("screen") == "\\\\.\\DISPLAY1");
        CHECK(main.value("pinned").toList().size() == 1);
        CHECK(main.value("widgets").toList() == (QVariantList{"presets", "shortcut:abc"}));
        CHECK(!list.at(1).toMap().contains("pinned"));
    }

    // apply: dock das janelas nova herda os fixados; preset sem docks desliga e guarda a lista
    {
        const QVariantMap other{{"docks", QVariantMap{{"windowsDock", "mac"},
                                                      {"list", QVariantList{QVariantMap{{"id", "mac"}}}}}}};
        const QVariantMap out = apply(userShell(), other);
        const QVariantMap mac = out.value("docks").toMap().value("list").toList().first().toMap();
        CHECK(mac.value("pinned").toList().size() == 1);
        CHECK(!mac.contains("screen"));

        const QVariantMap none = apply(userShell(), {{"tabs", QVariantList{"Pesquisa"}}});
        CHECK(none.value("docks").toMap().value("enabled") == false);
        CHECK(none.value("docks").toMap().value("list").toList().size() == 1);

        const QVariantMap off = apply(userShell(), {{"docks", QVariantMap{{"enabled", false}}}});
        CHECK(off.value("docks").toMap().value("enabled") == false);
        CHECK(off.value("docks").toMap().value("list").toList().first().toMap().value("pinned").toList().size() == 1);
    }

    // apply de um preset importado com coisa pessoal: o pessoal dele não entra
    {
        QVariantMap foreign = userShell();
        foreign.insert("language", "pt-BR");
        const QVariantMap out = apply({{"language", "en"}}, foreign);
        CHECK(out.value("language") == "en");
        CHECK(!out.contains("tray"));
        CHECK(!out.contains("hotkeys"));
        CHECK(!out.value("widgets").toMap().contains("screens"));
    }

    // canonical: ordem das chaves não importa
    {
        const QVariantMap a{{"b", 1}, {"a", QVariantMap{{"y", 2}, {"x", 3}}}};
        QVariantMap b;
        b.insert("a", QVariantMap{{"x", 3}, {"y", 2}});
        b.insert("b", 1.0);
        CHECK(canonical(a, {}) == canonical(b, {}));
        CHECK(canonical(a, {}) != canonical(a, {{"frame", 1}}));
    }

    // fileName
    {
        CHECK(fileName("Meu: setup?") == "Meu setup");
        CHECK(fileName("  ") == "preset");
        CHECK(fileName("a/b") == "a b");
    }

    if (failures == 0)
        std::printf("presets: tudo certo\n");
    return failures == 0 ? 0 : 1;
}
