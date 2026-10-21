# Traduções

O texto do código é o português (pt-BR). O inglês fica em `tamashi_en.ts`,
compilado para dentro do exe no build. `tamashi_pt_BR.ts` é gerado pelo Qt
(só plurais) e não precisa de mão.

## Texto novo

- QML: `text: qsTr("Abrir")`; com valor, `qsTr("Versão %1").arg(v)` (nunca
  `qsTr("Versão ") + v`, o inglês precisa poder mudar a ordem).
- C++: `tr("…")` numa classe com `Q_OBJECT`; fora dela,
  `QCoreApplication::translate("Contexto", "…")`.
- Nome que também é chave (abas no `shell.json`, painéis, seções da Config):
  guarde e compare o português e mostre com `qsTranslate("Names", nome)`.
  Nome novo desse tipo entra na lista `kNames` de `src/config/language.cpp`.
- Marca e atalho (Claude, Tamashi, Win+Tab) ficam sem `qsTr`.

Depois, para pôr os textos novos no `.ts` e traduzir:

```
cmake --build build --target update_translations
```

e preencha os `<translation type="unfinished">` em `tamashi_en.ts` (à mão ou
no Qt Linguist, `E:\Qt\6.8.3\msvc2022_64\bin\linguist.exe`). Texto sem
tradução aparece em português no modo inglês; nada quebra.
