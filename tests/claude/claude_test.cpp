// Testes do núcleo dos hooks do Claude (só QtCore).
#include "claude/hookevent.h"

#include <QCoreApplication>
#include <QJsonArray>

#include <cstdio>

static int failures = 0;
#define CHECK(cond) do { if (!(cond)) { ++failures; std::fprintf(stderr, "FALHOU %s:%d: %s\n", __FILE__, __LINE__, #cond); } } while (0)

// navegação por chaves (o operator[] encadeado do QJsonValue não compila aqui)
static QJsonValue g(QJsonValue v, std::initializer_list<const char *> path)
{
    for (const char *k : path)
        v = v.toObject().value(QLatin1String(k));
    return v;
}

int main(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);

    CHECK(claude::activityText("Edit", {{"file_path", "E:/x/qml/Island.qml"}}) == "Editando Island.qml");
    CHECK(claude::activityText("Write", {{"file_path", "a/b.cpp"}}) == "Editando b.cpp");
    CHECK(claude::activityText("Read", {{"file_path", "a/b.cpp"}}) == "Lendo b.cpp");
    CHECK(claude::activityText("Grep", {}) == "Procurando");
    CHECK(claude::activityText("Glob", {}) == "Procurando");
    CHECK(claude::activityText("Bash", {{"command", "cmake --build build"}}) == "Compilando");
    CHECK(claude::activityText("Bash", {{"command", "bun run build"}}) == "Compilando");
    CHECK(claude::activityText("Bash", {{"command", "bun test"}}) == "Testando");
    CHECK(claude::activityText("Bash", {{"command", "ls"}, {"description", "Lista arquivos"}}) == "Lista arquivos");
    CHECK(claude::activityText("Bash", {{"command", "git status"}}) == "Rodando git status");
    CHECK(claude::activityText("Agent", {{"description", "Revisar spec"}}) == "Agente: Revisar spec");
    CHECK(claude::activityText("WebFetch", {}) == "Pesquisando");
    CHECK(claude::activityText("", {}) == "Pensando");
    CHECK(claude::projectName("E:\\Projetos26\\tamashi") == "tamashi");
    CHECK(claude::projectName("E:/p/app/") == "app");

    // permissão
    auto p = claude::parseHook(R"({"session_id":"s1","cwd":"E:/p/app","tool_name":"Bash",
        "tool_input":{"command":"bun run build"},"permission_suggestions":[{"type":"addRules"}]})", "PermissionRequest");
    CHECK(p.kind == claude::Kind::Permission && p.sessionId == "s1");
    auto allow = claude::permissionReply("always", p).value("hookSpecificOutput").toObject().value("decision").toObject();
    CHECK(allow.value("behavior") == "allow" && allow.value("updatedPermissions").toArray().size() == 1);
    CHECK(g(claude::permissionReply("deny", p), {"hookSpecificOutput", "decision", "behavior"}) == "deny");
    CHECK(g(claude::permissionReply("deny", p), {"hookSpecificOutput", "decision", "message"}) == "Negado pela ilha do Tamashi");
    auto plain = claude::permissionReply("allow", p).value("hookSpecificOutput").toObject().value("decision").toObject();
    CHECK(plain.value("behavior") == "allow" && !plain.contains("updatedPermissions"));

    // sem addRules nas sugestões: a ilha monta a regra
    auto p2 = claude::parseHook(R"({"session_id":"s1","tool_name":"Bash","tool_input":{"command":"echo a && echo b"},
        "permission_suggestions":[{"type":"addDirectories","directories":["C:\\x"],"destination":"session"},
        {"type":"setMode","mode":"acceptEdits","destination":"session"}]})", "PermissionRequest");
    auto up = g(claude::permissionReply("always", p2), {"hookSpecificOutput", "decision", "updatedPermissions"}).toArray();
    CHECK(up.size() == 1);
    const QJsonObject r0 = up.at(0).toObject();
    CHECK(r0.value("type") == "addRules" && r0.value("behavior") == "allow" && r0.value("destination") == "localSettings");
    CHECK(r0.value("rules").toArray().at(0).toObject().value("toolName") == "Bash");
    CHECK(r0.value("rules").toArray().at(0).toObject().value("ruleContent") == "echo a && echo b");
    auto p3 = claude::parseHook(R"({"tool_name":"Edit","tool_input":{"file_path":"E:/a.txt"}})", "PermissionRequest");
    auto up3 = g(claude::permissionReply("always", p3), {"hookSpecificOutput", "decision", "updatedPermissions"}).toArray();
    CHECK(up3.at(0).toObject().value("rules").toArray().at(0).toObject().value("ruleContent") == "E:/a.txt");

    // escolha desconhecida não libera; "always" sem conteúdo vira allow simples
    CHECK(claude::permissionReply("", p).isEmpty() && claude::permissionReply("alow", p).isEmpty());
    auto p4 = claude::parseHook(R"({"tool_name":"WebFetch","tool_input":{"url":"https://x"}})", "PermissionRequest");
    auto d4 = g(claude::permissionReply("always", p4), {"hookSpecificOutput", "decision"}).toObject();
    CHECK(d4.value("behavior") == "allow" && !d4.contains("updatedPermissions"));

    // pergunta com duas questões
    auto q = claude::parseHook(R"({"session_id":"s1","tool_name":"AskUserQuestion","tool_input":{"questions":[
        {"question":"Cor?","options":[{"label":"Laranja"}]},{"question":"Tamanho?","options":[{"label":"P"}]}]}})", "PreToolUse");
    CHECK(q.kind == claude::Kind::Question);
    auto qa = g(claude::questionReply({"Laranja", "P"}, q), {"hookSpecificOutput"}).toObject();
    CHECK(qa.value("permissionDecision") == "allow" && qa.value("hookEventName") == "PreToolUse");
    const QJsonObject ui = qa.value("updatedInput").toObject();
    CHECK(ui.value("questions").toArray().size() == 2);
    CHECK(ui.value("answers").toObject().size() == 2);
    CHECK(ui.value("answers").toObject().value("Cor?") == "Laranja" && ui.value("answers").toObject().value("Tamanho?") == "P");
    auto qd = g(claude::questionReply({"Laranja", "P"}, q, true), {"hookSpecificOutput"}).toObject();
    CHECK(qd.value("permissionDecision") == "deny");
    CHECK(qd.value("permissionDecisionReason").toString().contains("Cor? = Laranja")
          && qd.value("permissionDecisionReason").toString().contains("Tamanho? = P"));

    // campos extras
    auto s = claude::parseHook(R"({"session_id":"s2","stop_hook_active":true,"last_assistant_message":"feito",
        "background_tasks":[{"id":"b1"}],"agent_id":"a1","agent_type":"Explore","tool_response":{"backgroundTaskId":"b1"},
        "ancestors":[10,20]})", "Stop");
    CHECK(s.kind == claude::Kind::Stop && s.stopHookActive && s.lastAssistantMessage == "feito");
    CHECK(s.backgroundTasks.size() == 1 && s.agentId == "a1" && s.agentType == "Explore");
    CHECK(s.toolResponse.value("backgroundTaskId") == "b1" && s.ancestors.size() == 2 && s.ancestors.at(1) == 20);
    CHECK(claude::parseHook("{}", "UserPromptSubmit").kind == claude::Kind::Prompt);
    CHECK(claude::parseHook("{}", "Bogus").kind == claude::Kind::Unknown);

    // stop
    const QJsonObject block{{"decision", "block"}, {"reason", "faz o commit"}};
    CHECK(claude::stopReply("faz o commit") == block);
    CHECK(claude::stopReply("").isEmpty());
    CHECK(claude::waitsForAnswer(claude::Kind::Stop) && !claude::waitsForAnswer(claude::Kind::PreTool));

    std::printf("%d falhas\n", failures);
    return failures ? 1 : 0;
}
