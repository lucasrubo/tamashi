import QtQuick

// Ícone de app pelo provedor appicon. Logo depois do login o shell ainda não
// conhece todos os apps (ícone vazio): tenta de novo algumas vezes, com mais
// espera a cada vez, em vez de ficar sem ícone até reiniciar o Tamashi.
Image {
    id: root

    property url icon
    property int attempt: 0

    source: root.icon.toString() === "" ? "" : root.icon + (attempt > 0 ? "?r=" + attempt : "")
    onIconChanged: attempt = 0
    onStatusChanged: {
        if (status === Image.Error && attempt < 6)
            retry.start()
    }

    Timer {
        id: retry
        interval: 2000 * (root.attempt + 1)
        onTriggered: root.attempt++
    }
}
