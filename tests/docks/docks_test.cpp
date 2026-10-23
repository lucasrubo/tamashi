// Testes do núcleo das docks (só QtCore).
#include "windows/dockcore.h"

#include <QCoreApplication>

#include <cstdio>

static int failures = 0;
#define CHECK(cond) do { if (!(cond)) { ++failures; std::fprintf(stderr, "FALHOU %s:%d: %s\n", __FILE__, __LINE__, #cond); } } while (0)

using namespace dockcore;

static QVariantMap dock(const QString &id, const QStringList &widgets = {}, const QVariantList &pinned = {})
{
    return {{"id", id}, {"widgets", QVariant(widgets)}, {"pinned", pinned}};
}
static QVariantMap docksOf(const QVariantList &list, const QString &windows = QString())
{
    QVariantMap m{{"list", list}};
    if (!windows.isEmpty())
        m["windowsDock"] = windows;
    return m;
}
static QVariantMap pin(const QString &exe, const QString &aumid = QString())
{
    return {{"aumid", aumid}, {"exe", exe}, {"name", "App"}};
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    // normalize: padrões
    {
        const QVariantList n = normalize({});
        CHECK(n.size() == 1);
        const QVariantMap d = n.first().toMap();
        CHECK(d["id"] == "main");
        CHECK(d["name"] == "Janelas");
        CHECK(d["edge"] == "bottom");
        CHECK(d["behavior"] == "maximized");
        CHECK(d["attach"] == "glued");
        CHECK(d["style"] == "frame");
        CHECK(d["shape"] == "pill");
        CHECK(d["iconSize"].toInt() == 40);
        CHECK(d["offset"].toDouble() == 0.5);
        CHECK(d["group"].toBool() == false);
        CHECK(d["screen"].toString().isEmpty());
        CHECK(d["pinned"].toList().isEmpty());
        CHECK(d["widgets"].toList().isEmpty());
        CHECK(d["locked"].toBool() == false);
        CHECK(d["apps"].toBool() == true);
    }
    // normalize: locked e apps (só bool vale; o resto cai no padrão)
    {
        const QVariantMap a = normalize(docksOf({QVariantMap{{"locked", true}, {"apps", false}}})).first().toMap();
        CHECK(a["locked"].toBool() == true);
        CHECK(a["apps"].toBool() == false);
        const QVariantMap b = normalize(docksOf({QVariantMap{{"locked", "sim"}, {"apps", 0}}})).first().toMap();
        CHECK(b["locked"].toBool() == false);
        CHECK(b["apps"].toBool() == true);
    }
    // normalize: valores inválidos
    {
        QVariantMap in{{"id", "x"}, {"edge", "diagonal"}, {"offset", 7},
                       {"widgets", QStringList{"claude", "media", "media", "apps"}},
                       {"iconSize", 41}, {"style", "neon"}};
        const QVariantMap d = normalize(docksOf({in})).first().toMap();
        CHECK(d["id"] == "x");
        CHECK(d["edge"] == "bottom");
        CHECK(d["offset"].toDouble() == 1.0);
        CHECK(d["widgets"].toStringList() == QStringList{"media"});
        CHECK(d["iconSize"].toInt() == 40);
        CHECK(d["style"] == "frame");
        CHECK(normalize(docksOf({QVariantMap{{"offset", -1}}})).first().toMap()["offset"].toDouble() == 0.0);
        CHECK(normalize(docksOf({QVariantMap{{"offset", "abc"}}})).first().toMap()["offset"].toDouble() == 0.5);
        CHECK(normalize(docksOf({QVariantMap{{"iconSize", 48}, {"edge", "left"}}})).first().toMap()["iconSize"].toInt() == 48);
    }
    // normalize: ids repetidos e widget repetido entre docks
    {
        const QVariantList n = normalize(docksOf({dock("a", {"media"}), dock("a", {"media", "tray"}), dock("")}));
        CHECK(n.size() == 3);
        const QString id1 = n[0].toMap()["id"].toString(), id2 = n[1].toMap()["id"].toString(), id3 = n[2].toMap()["id"].toString();
        CHECK(id1 == "a");
        CHECK(id2 != id1 && id3 != id1 && id2 != id3);
        CHECK(id2.size() == 7 && id2.startsWith('d'));
        CHECK(n[1].toMap()["widgets"].toStringList() == QStringList{"tray"});
    }

    // windowsDockId
    {
        const QVariantList n = normalize(docksOf({dock("a"), dock("b")}));
        CHECK(windowsDockId({{"windowsDock", "zz"}}, n) == "a");
        CHECK(windowsDockId({{"windowsDock", "b"}}, n) == "b");
        CHECK(windowsDockId({}, n) == "a");
    }

    // newId
    {
        const QString id = newId({"x"});
        CHECK(id.size() == 7 && id[0] == 'd');
        CHECK(id != "x");
    }

    // placeWidget
    {
        QVariantMap shell{{"docks", docksOf({dock("a", {"calendar"}), dock("b", {"notes"})})},
                          {"widgets", QVariantMap{{"corners", QVariantMap{{"right", QStringList{"media", "tray"}}}}}}};
        const QVariantMap r = placeWidget(shell, "media", "a", -1);
        CHECK(!r.isEmpty());
        QVariantMap corners = r["corners"].toMap();
        CHECK(corners.size() == 1);
        CHECK(corners["right"].toStringList() == QStringList{"tray"});
        const QVariantList list = r["docks"].toMap()["list"].toList();
        CHECK(list[0].toMap()["widgets"].toStringList() == (QStringList{"calendar", "media"}));
        CHECK(r["docks"].toMap().contains("enabled") && r["docks"].toMap().contains("windowsDock"));

        // índice no começo e vindo de outra dock
        const QVariantMap r2 = placeWidget(shell, "notes", "a", 0);
        const QVariantList l2 = r2["docks"].toMap()["list"].toList();
        CHECK(l2[0].toMap()["widgets"].toStringList() == (QStringList{"notes", "calendar"}));
        CHECK(l2[1].toMap()["widgets"].toStringList().isEmpty());

        // canto em formato antigo (string solta) e remoção do canto vazio
        QVariantMap shell2 = shell;
        shell2["widgets"] = QVariantMap{{"corners", QVariantMap{{"left", "media"}}}};
        CHECK(placeWidget(shell2, "media", "a", -1)["corners"].toMap().isEmpty());

        CHECK(placeWidget(shell, "claude", "a", -1).isEmpty());
        CHECK(placeWidget(shell, "media", "nao-existe", -1).isEmpty());

        // dockId "" tira de todas as docks
        const QVariantMap r3 = placeWidget(shell, "calendar", "", -1);
        const QVariantList l3 = r3["docks"].toMap()["list"].toList();
        CHECK(l3[0].toMap()["widgets"].toStringList().isEmpty());
        CHECK(l3[1].toMap()["widgets"].toStringList() == QStringList{"notes"});
    }

    // effectiveCorners
    {
        const QVariantList n = normalize(docksOf({dock("a", {"media"})}));
        const QVariantMap corners{{"right", QStringList{"media"}}};
        CHECK(effectiveCorners(corners, n, true).isEmpty());
        CHECK(effectiveCorners(corners, n, false) == corners);
        const QVariantMap mixed{{"right", QStringList{"media", "tray"}}};
        CHECK(effectiveCorners(mixed, n, true)["right"].toStringList() == QStringList{"tray"});
    }

    // migrate
    {
        CHECK(migrate({}, false).isEmpty());
        const QVariantMap P = pin("C:/x/a.exe");
        const QVariantMap m = migrate({{"apps", QVariantMap{{"pinned", QVariantList{P}}}}}, true);
        CHECK(m["enabled"] == false);
        CHECK(m["windowsDock"] == "main");
        const QVariantList l = m["list"].toList();
        CHECK(l.size() == 1 && l[0].toMap()["id"] == "main");
        CHECK(l[0].toMap()["pinned"].toList() == QVariantList{P});
        CHECK(!migrate({}, true).isEmpty());
        CHECK(migrate({{"docks", QVariantMap{{"enabled", true}}}}, true).isEmpty());
        // instalação nova: o Docks grava docks.enabled=true na 1ª execução; depois outra
        // config cria o resto do shell.json; ao reiniciar não migra (docks seguem ligadas)
        const QVariantMap afterFresh{{"docks", QVariantMap{{"enabled", true}}},
                                     {"apps", QVariantMap{{"pinned", QVariantList{P}}}},
                                     {"island", QVariantMap{{"mode", "auto"}}}};
        CHECK(migrate(afterFresh, true).isEmpty());
        // sem o marcador seria tratado como usuário antigo (docks desligadas)
        CHECK(migrate({{"apps", QVariantMap{{"pinned", QVariantList{P}}}}}, true)["enabled"] == false);
    }

    // decideOwner
    {
        const qint64 t0 = 1000000;
        auto fresh = [&] { return QList<Launch>{{"d1", "e:x", t0}}; };
        QList<Launch> p = fresh();
        CHECK(decideOwner(p, {"e:x", 5, "x.exe"}, {}, t0 + 1000) == "d1");
        CHECK(p.isEmpty());
        p = fresh();
        CHECK(decideOwner(p, {"e:x", 5, "x.exe"}, {}, t0 + 31000).isEmpty());
        CHECK(p.isEmpty());
        p = fresh();
        CHECK(decideOwner(p, {"e:x", 5, "x.exe"}, {}, t0 + 30000) == "d1"); // 30 000 ainda vale
        // anotação de outro app não é consumida
        p = fresh();
        CHECK(decideOwner(p, {"e:y", 5, "y.exe"}, {}, t0 + 10).isEmpty());
        CHECK(p.size() == 1);
        // a mais antiga do mesmo app
        p = {{"d2", "e:x", t0 + 5}, {"d1", "e:x", t0}};
        CHECK(decideOwner(p, {"e:x", 5, "x.exe"}, {}, t0 + 10) == "d1");
        CHECK(p.size() == 1 && p[0].dock == "d2");
        // regra 2
        p.clear();
        CHECK(decideOwner(p, {"e:y", 7, "y.exe"}, {"d2", "e:y", 7}, t0) == "d2");
        CHECK(decideOwner(p, {"e:y", 7, "Explorer.EXE"}, {"d2", "e:y", 7}, t0).isEmpty());
        CHECK(decideOwner(p, {"e:y", 7, "applicationframehost.exe"}, {"d2", "e:y", 7}, t0).isEmpty());
        CHECK(decideOwner(p, {"e:y", 7, "y.exe"}, {"", "e:y", 7}, t0).isEmpty());
        CHECK(decideOwner(p, {"e:y", 7, "y.exe"}, {"d2", "e:z", 7}, t0).isEmpty());
        CHECK(decideOwner(p, {"e:y", 7, "y.exe"}, {"d2", "e:y", 8}, t0).isEmpty());
        // regra 1 casa por qualquer chave: anotada pelo AUMID, janela sem AUMID (e vice-versa)
        p = {{"d1", "a:foo.app", t0, "e:c:/x/foo.exe"}};
        CHECK(decideOwner(p, {"e:c:/x/foo.exe", 5, "foo.exe", "e:c:/x/foo.exe"}, {}, t0 + 1) == "d1");
        p = {{"d1", "e:c:/x/foo.exe", t0, "e:c:/x/foo.exe"}};
        CHECK(decideOwner(p, {"a:foo.app", 5, "foo.exe", "e:c:/x/foo.exe"}, {}, t0 + 1) == "d1");
        // exe diferente e AUMID diferente: não casa; chave vazia ou "e:" não casa
        p = {{"d1", "a:foo.app", t0, "e:c:/x/foo.exe"}};
        CHECK(decideOwner(p, {"a:bar.app", 5, "bar.exe", "e:c:/x/bar.exe"}, {}, t0 + 1).isEmpty());
        p = {{"d1", "a:foo.app", t0, ""}};
        CHECK(decideOwner(p, {"a:bar.app", 5, "bar.exe", ""}, {}, t0 + 1).isEmpty());
        p = {{"d1", "e:", t0, ""}};
        CHECK(decideOwner(p, {"e:", 5, "", ""}, {}, t0 + 1).isEmpty());
        // exeKeyOf: hospedeiros não têm chave de exe
        CHECK(exeKeyOf("C:\\X\\Foo.exe") == "e:c:/x/foo.exe");
        CHECK(exeKeyOf("").isEmpty());
        CHECK(exeKeyOf("C:\\Windows\\explorer.exe").isEmpty());
        CHECK(exeKeyOf("C:/Windows/System32/ApplicationFrameHost.exe").isEmpty());
        // regra 1 antes da 2
        p = {{"d1", "e:y", t0}};
        CHECK(decideOwner(p, {"e:y", 7, "y.exe"}, {"d2", "e:y", 7}, t0 + 1) == "d1");
    }

    // ownerAfterRestart / appKeyOf
    {
        CHECK(appKeyOf("Foo.App", "C:/x.exe") == "a:foo.app");
        CHECK(appKeyOf("", "C:\\Prog\\X.exe") == "e:c:/prog/x.exe");
        const QVariantMap px = pin("x");
        const QVariantList both = normalize(docksOf({dock("main"), dock("a", {}, {px}), dock("b", {}, {px})}, "main"));
        CHECK(ownerAfterRestart("e:x", both, "main").isEmpty());
        const QVariantList one = normalize(docksOf({dock("main", {}, {px}), dock("a", {}, {px}), dock("b")}, "main"));
        CHECK(ownerAfterRestart("e:x", one, "main") == "a");
        CHECK(ownerAfterRestart("e:nada", one, "main").isEmpty());
        // dock só de widgets não conta (nem para o ambíguo)
        QVariantMap wa = dock("a", {}, {px});
        wa["apps"] = false;
        const QVariantList widgetsOnly = normalize(docksOf({dock("main"), wa, dock("b", {}, {px})}, "main"));
        CHECK(ownerAfterRestart("e:x", widgetsOnly, "main") == "b");
        const QVariantList onlyW = normalize(docksOf({dock("main"), wa}, "main"));
        CHECK(ownerAfterRestart("e:x", onlyW, "main").isEmpty());
    }

    // showsIn
    {
        const QVariantList l = normalize(docksOf({dock("main"), dock("a")}, "main"));
        CHECK(showsIn("", "a", l, "main"));
        CHECK(showsIn("", "", l, "main"));
        CHECK(showsIn("a", "a", l, "main"));
        CHECK(!showsIn("a", "", l, "main"));
        CHECK(!showsIn("a", "b", l, "main"));
        CHECK(showsIn("main", "", l, "main"));
        CHECK(showsIn("main", "main", l, "main"));
        CHECK(!showsIn("main", "a", l, "main"));
        CHECK(showsIn("main", "dsumiu", l, "main")); // dock que não existe mais
        // dono que é dock só de widgets: como sem dono (dock das janelas)
        QVariantMap w = dock("w");
        w["apps"] = false;
        const QVariantList lw = normalize(docksOf({dock("main"), dock("a"), w}, "main"));
        CHECK(showsIn("main", "w", lw, "main"));
        CHECK(!showsIn("w", "w", lw, "main"));
        CHECK(!showsIn("a", "w", lw, "main"));
        CHECK(showsIn("a", "a", lw, "main"));
        CHECK(!showsIn("main", "a", lw, "main"));
    }

    // maxReserve: a maior da borda+tela, sem somar
    {
        const QList<Reserve> r{{"A", "bottom", 40}, {"A", "bottom", 56}, {"A", "top", 30}, {"B", "bottom", 70}};
        CHECK(maxReserve(r, "A", "bottom") == 56);
        CHECK(maxReserve(r, "A", "top") == 30);
        CHECK(maxReserve(r, "B", "bottom") == 70);
        CHECK(maxReserve(r, "A", "left") == 0);
        CHECK(maxReserve({}, "A", "bottom") == 0);
    }

    // blockedSpots / dockAtSpot: tela de 1920 x 1080
    {
        // embaixo no meio (800..1120): só "bottom"
        const QList<Span> mid{{"m", "A", "bottom", 800, 1120, 1920}};
        CHECK(blockedSpots(mid, "A") == QStringList{"bottom"});
        CHECK(blockedSpots(mid, "B").isEmpty());
        CHECK(dockAtSpot(mid, "bottom", "A") == "m");
        CHECK(dockAtSpot(mid, "bottom-left", "A").isEmpty());
        // fora do meio (centro ± 140 = 820..1100) e dos cantos (200 px): nada
        CHECK(blockedSpots({{"m", "A", "bottom", 300, 800, 1920}}, "A").isEmpty());
        CHECK(blockedSpots({{"m", "A", "bottom", 300, 821, 1920}}, "A") == QStringList{"bottom"});
        // no canto de baixo à esquerda: o canto pertence também à borda esquerda
        CHECK(blockedSpots({{"m", "A", "bottom", 30, 260, 1920}}, "A") == QStringList{"bottom-left"});
        CHECK(blockedSpots({{"m", "A", "left", 900, 1050, 1080}}, "A") == QStringList{"bottom-left"});
        CHECK(blockedSpots({{"m", "A", "left", 400, 600, 1080}}, "A") == QStringList{"left"});
        CHECK(blockedSpots({{"m", "A", "right", 10, 100, 1080}}, "A") == QStringList{"top-right"});
        // borda inteira: os três lugares dela
        CHECK(blockedSpots({{"m", "A", "top", 20, 1900, 1920}}, "A") == (QStringList{"top-left", "top", "top-right"}));
        // duas docks no mesmo lugar: a que cobre mais
        const QList<Span> two{{"a", "A", "bottom", 1000, 1110, 1920}, {"b", "A", "bottom", 700, 1000, 1920}};
        CHECK(dockAtSpot(two, "bottom", "A") == "b");
        // sem comprimento: não conta
        CHECK(blockedSpots({{"m", "A", "bottom", 800, 1120, 0}}, "A").isEmpty());
    }

    // spotConflicts: painéis num lugar coberto entram na dock
    {
        const QList<Span> spans{{"m", "P", "bottom", 800, 1120, 1920}, {"s", "S", "top", 20, 260, 1920}};
        SpotContext ctx;
        ctx.primary = "P";
        ctx.screens = {"P", "S"};
        ctx.islandPosition = "top";
        const QVariantMap corners{{"bottom", QStringList{"media", "claude"}}, {"top-left", QStringList{"tray"}},
                                  {"right", QStringList{"power"}}};
        QStringList stuck;
        // fora do Estender: a principal é a referência (a dock de S no top-left não conta)
        QList<Move> m = spotConflicts(corners, spans, ctx, &stuck);
        CHECK(m.size() == 1 && m[0].panel == "media" && m[0].dock == "m");
        CHECK(stuck == QStringList{"claude"});
        // Estender: o painel na tela dele
        ctx.extend = true;
        ctx.panelScreens = {{"tray", "S"}};
        m = spotConflicts(corners, spans, ctx);
        CHECK(m.size() == 2);
        // na ordem dos lugares (top-left antes de bottom)
        CHECK(m.size() == 2 && m[0].panel == "tray" && m[0].dock == "s" && m[1].panel == "media");
        // tela gravada que não existe: a principal
        ctx.panelScreens = {{"tray", "X"}};
        CHECK(spotConflicts(corners, spans, ctx).size() == 1);
        // desligado não conta; no lugar da ilha também não
        ctx.off = {"media"};
        CHECK(spotConflicts(corners, spans, ctx).isEmpty());
        ctx.off = {};
        ctx.islandPosition = "bottom";
        CHECK(spotConflicts(corners, spans, ctx).isEmpty());
        // ...a não ser numa tela sem ilha (Estender, ilha só na principal)
        ctx.islandPrimaryOnly = true;
        ctx.panelScreens = {{"media", "S"}};
        const QList<Span> onS{{"q", "S", "bottom", 800, 1120, 1920}};
        m = spotConflicts(corners, onS, ctx);
        CHECK(m.size() == 1 && m[0].panel == "media" && m[0].dock == "q");
    }
    // spotConflicts: ids que a borda não mostra (abas, bolhas) não entram em dock nem ficam presos
    {
        const QList<Span> spans{{"m", "P", "bottom", 800, 1120, 1920}};
        SpotContext ctx;
        ctx.primary = "P";
        ctx.screens = {"P"};
        ctx.islandPosition = "top";
        const QVariantMap corners{{"bottom", QStringList{"search", "apps", "cpu", "notes"}}};
        QStringList stuck;
        const QList<Move> m = spotConflicts(corners, spans, ctx, &stuck);
        CHECK(m.size() == 1 && m[0].panel == "notes" && m[0].dock == "m");
        CHECK(stuck.isEmpty());
    }

    if (failures == 0)
        std::puts("docks_tests: OK");
    return failures ? 1 : 0;
}
