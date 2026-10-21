# Filme do hero

<context>
O Tamashi troca a barra de tarefas do Windows por uma ilha que abre quando você precisa.
Este filme passa mudo e em loop no hero do site, e tem uma versão de lançamento. Tem que se entender sem som.
Leia `BRAND.md` primeiro; aqui só entra a história.
</context>

<inputs>
1920x1080, 60 fps, escuro, 17 compassos a 120 BPM, 34 s. Mudo. Os tempos exatos vivem em `src/videos/hero/cues.ts`.
</inputs>

<direction>
Calmo e preciso, como a ilha: abre na mola, faz a coisa e se recolhe.
Ingredientes: a Tama · frases grandes palavra por palavra · magic moves com a ilha viajando · cursor do Windows, moldura da tela, logo do Claude na frase.
Proibido: brilho, partículas extras (a Tama já é a única), chat completo do Claude, números de uso inventados como promessa.
</direction>

<structure>
120 BPM, 4/4, 17 compassos. 1 tempo = 0,5 s. Algo acontece em todo tempo.
A Tama fica na tela o filme todo: ao lado das frases e, nas cenas, no canto de baixo à esquerda,
explicando num balão o que a ilha mostra (falas em `SPEECH`, `cues.ts`).

| Compasso | Tempo (s) | O que acontece | A Tama fala |
|---|---|---|---|
| 1 | 0 a 2 | Moldura e onda de luz. A Tama se forma no centro; a pílula nasce no topo, com a pasta fixada na bolha da esquerda. | |
| 2 | 2 a 4 | Frase: "Tudo a um gesto de distância". A Tama ao lado. | |
| 3 a 4 | 4 a 8 | **Pesquisa.** Tecla Win; a ilha abre na Pesquisa; "calc" digitado; resultados entram. | "Aperte Win e digite: apps, contas e a web." |
| 5 a 6 | 8 a 12 | **Apps.** A aba passa para Apps; o cursor arrasta um app fixado duas casas. | "Seus apps fixados. Arraste para reordenar." |
| 7 a 8 | 12 a 16 | **Controles** (botão ao lado do sino): o Bluetooth liga; o volume sobe de 33% a 70%. | "Som, Bluetooth e Wi-Fi sem abrir as Configurações." |
| 9 | 16 a 18 | Frase: "O Claude trabalha. Você acompanha." | |
| 10 a 11 | 18 a 22 | **Claude.** Pílula ao vivo, bolhas, card de permissão, clique em Permitir, "Pronto 0:41". A Tama fica roxa (pensando). | "O Claude pede permissão aqui. Você responde num clique." |
| 12 a 13 | 22 a 26 | **Temas.** Config › Tema e cores; um clique por tempo: vermelho, roxo, azul. | "Personalize do seu jeito!" |
| 14 a 15 | 26 a 30 | **Widget.** Notificações; clique direito no sino; "Enviar Notificações para"; canto de baixo à direita; a lista viaja e o painel cresce da moldura; recolhido, vira o arco vermelho no canto. | "Clique direito num painel e mande ele para a borda." (sai no clique) |
| 16 a 17 | 30 a 34 | Final: a Tama, azul, volta para o lado; "A barra do Windows / virou uma ilha viva."; tudo recolhe e a Tama se desfaz. Último quadro igual ao primeiro (medido: diferença máxima 2/255). | |
</structure>

<start>
Antes de montar as cenas: esta tabela e três quadros de estilo (abertura, Pesquisa, card de permissão do Claude). Esperar o OK.
</start>
