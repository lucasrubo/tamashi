pragma ComponentBehavior: Bound

import QtQuick
import Tamashi

// Config > Aparência > Presets: o jeito de usar guardado com nome. Clicar
// aplica na hora; cada um renomeia, atualiza com a config atual, exporta,
// restaura (de fábrica mexido) e apaga. Sobrescrever e apagar pedem um
// segundo clique em até 3 s.
ConfigSection {
    id: sec

    readonly property string here: "Aparência · Presets"
    readonly property string iconFont: "Segoe Fluent Icons"
    // "<ação>:<id>" esperando o segundo clique.
    property string armed: ""
    // Preset com o nome em edição ("" = nenhum).
    property string renaming: ""
    // Aviso do último exportar/importar.
    property string notice: ""

    Timer {
        id: disarm
        interval: 3000
        onTriggered: sec.armed = ""
    }
    Timer {
        id: noticeTimer
        interval: 5000
        onTriggered: sec.notice = ""
    }
    function arm(key) {
        if (armed === key) {
            armed = ""
            return true
        }
        armed = key
        disarm.restart()
        return false
    }
    function say(text) {
        notice = text
        noticeTimer.restart()
    }
    function editField(input) {
        sec.tab.fieldItem = input
        sec.tab.editingField = true
        input.forceActiveFocus()
    }
    function endEdit(input) {
        input.focus = false
        sec.tab.editingField = false
    }
    Connections {
        target: Presets
        function onImported(name) { sec.say(qsTr("Importado: %1").arg(name)) }
        function onExported(path) { sec.say(qsTr("Exportado para %1").arg(path)) }
        function onFailed(message) { sec.say(message) }
    }

    // Guardar a config de agora com um nome.
    SettingRow {
        id: saveRow
        label: qsTr("Salvar a config atual")
        section: sec.here
        keywords: "preset salvar guardar novo layout perfil"
        Row {
            spacing: 6
            Rectangle {
                width: 170
                height: 28
                radius: 14
                color: Qt.alpha(sec.text.primary, 0.05)
                border.width: 1
                border.color: newName.activeFocus ? Qt.alpha(sec.text.accent, 0.5) : Qt.alpha(sec.text.primary, 0.08)
                TextInput {
                    id: newName
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: sec.text.primary
                    selectionColor: Qt.alpha(sec.text.accent, 0.4)
                    font.pixelSize: 12
                    clip: true
                    selectByMouse: true
                    maximumLength: 40
                    onAccepted: saveButton.clicked()
                    Keys.onEscapePressed: { text = ""; sec.endEdit(newName) }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: newName.text === "" && !newName.activeFocus
                        text: qsTr("Nome do preset")
                        color: sec.text.secondary
                        font.pixelSize: 12
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: !newName.activeFocus
                    cursorShape: Qt.IBeamCursor
                    onClicked: sec.editField(newName)
                }
            }
            PillButton {
                id: saveButton
                label: qsTr("Salvar")
                accent: true
                onClicked: {
                    const name = Presets.freeName(newName.text.trim() !== "" ? newName.text.trim() : qsTr("Meu preset"))
                    Presets.saveAs(name)
                    newName.text = ""
                    sec.endEdit(newName)
                    sec.say(qsTr("Salvo: %1").arg(name))
                }
            }
        }
    }

    // A lista: o ativo marcado; clicar no nome aplica.
    SettingRow {
        label: ""
        section: sec.here
        keywords: "preset aplicar trocar renomear sobrescrever atualizar apagar exportar restaurar minimal completo dock clássico"
        Column {
            width: sec.tab.listWidth
            spacing: 4
            Repeater {
                model: Presets.list
                delegate: Rectangle {
                    id: row
                    required property var modelData
                    readonly property string pid: modelData.id
                    readonly property bool active: pid === Presets.active
                    readonly property bool editing: sec.renaming === pid
                    width: parent.width
                    height: 40
                    radius: 12
                    color: active ? Qt.alpha(sec.text.accent, 0.14)
                         : applyArea.containsMouse ? Qt.alpha(sec.text.primary, 0.07) : Qt.alpha(sec.text.primary, 0.03)

                    MouseArea {
                        id: applyArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !row.editing
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Presets.apply(row.pid)
                    }
                    Text {
                        id: mark
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        text: row.active ? "" : ""
                        font.family: sec.iconFont
                        font.pixelSize: 12
                        color: sec.text.accent
                    }
                    Column {
                        visible: !row.editing
                        anchors.left: mark.right
                        anchors.leftMargin: 4
                        anchors.right: actions.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            width: parent.width
                            text: row.modelData.name
                            elide: Text.ElideRight
                            color: row.active ? sec.text.accent : sec.text.primary
                            font.pixelSize: 13
                            font.weight: row.active ? Font.DemiBold : Font.Normal
                        }
                        Text {
                            width: parent.width
                            visible: text !== ""
                            text: row.active && Presets.dirty ? qsTr("Ativo · alterado")
                                : row.modelData.factory ? (row.modelData.edited ? qsTr("De fábrica · editado") : qsTr("De fábrica"))
                                : ""
                            elide: Text.ElideRight
                            color: sec.text.secondary
                            font.pixelSize: 11
                        }
                    }
                    // Renomear: o nome vira campo; Enter grava, Esc desiste.
                    Rectangle {
                        visible: row.editing
                        anchors.left: mark.right
                        anchors.leftMargin: 4
                        anchors.right: actions.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        radius: 14
                        color: Qt.alpha(sec.text.primary, 0.05)
                        border.width: 1
                        border.color: Qt.alpha(sec.text.accent, 0.5)
                        TextInput {
                            id: renameInput
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: sec.text.primary
                            selectionColor: Qt.alpha(sec.text.accent, 0.4)
                            font.pixelSize: 12
                            clip: true
                            selectByMouse: true
                            maximumLength: 40
                            onAccepted: {
                                Presets.rename(row.pid, text)
                                sec.renaming = ""
                                sec.endEdit(renameInput)
                            }
                            Keys.onEscapePressed: { sec.renaming = ""; sec.endEdit(renameInput) }
                        }
                    }
                    Row {
                        id: actions
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        IconAction {
                            glyph: row.editing ? "" : ""
                            tip: row.editing ? qsTr("Pronto") : qsTr("Renomear")
                            onClicked: {
                                if (row.editing) {
                                    renameInput.accepted()
                                } else {
                                    sec.renaming = row.pid
                                    renameInput.text = row.modelData.name
                                    renameInput.selectAll()
                                    sec.editField(renameInput)
                                }
                            }
                        }
                        IconAction {
                            readonly property bool isArmed: sec.armed === "overwrite:" + row.pid
                            glyph: ""
                            hot: isArmed
                            tip: isArmed ? qsTr("Clique de novo para trocar pela config atual") : qsTr("Atualizar com a config atual")
                            onClicked: {
                                if (sec.arm("overwrite:" + row.pid)) {
                                    Presets.overwrite(row.pid)
                                    sec.say(qsTr("Atualizado: %1").arg(row.modelData.name))
                                }
                            }
                        }
                        IconAction {
                            glyph: ""
                            tip: qsTr("Exportar como arquivo")
                            onClicked: Presets.exportPreset(row.pid)
                        }
                        IconAction {
                            visible: row.modelData.edited
                            glyph: ""
                            tip: qsTr("Voltar ao original de fábrica")
                            onClicked: Presets.restore(row.pid)
                        }
                        IconAction {
                            readonly property bool isArmed: sec.armed === "remove:" + row.pid
                            glyph: ""
                            hot: isArmed
                            tip: isArmed ? qsTr("Clique de novo para apagar") : qsTr("Apagar")
                            onClicked: {
                                if (sec.arm("remove:" + row.pid))
                                    Presets.remove(row.pid)
                            }
                        }
                    }
                }
            }
        }
    }

    SettingRow {
        label: qsTr("Preset de um amigo")
        section: sec.here
        keywords: "preset importar arquivo abrir amigo compartilhar tamashi-preset"
        PillButton {
            label: qsTr("Importar…")
            onClicked: Presets.importPreset()
        }
    }
    SettingRow {
        label: qsTr("Presets de fábrica apagados")
        section: sec.here
        keywords: "preset fábrica restaurar padrão minimal completo dock clássico"
        available: Presets.factoryHidden
        PillButton {
            label: qsTr("Trazer de volta")
            onClicked: Presets.restoreFactory()
        }
    }
    SettingNote {
        section: sec.here
        shownWhen: sec.notice !== "" && !sec.tab.filtering && sec.tab.section === sec.here
        text: sec.notice
        pinned: true
        color: sec.text.accent
    }
    SettingNote {
        target: saveRow
        section: sec.here
        text: qsTr("Um preset guarda onde mora cada widget (ilha, bordas, docks), as docks, a ilha e a aparência. "
                 + "Ficam de fora o que é seu: apps fixados, bandeja, notas, Claude, atalhos, idioma e telas. "
                 + "Para mandar o seu a um amigo, exporte o arquivo; ele importa aqui.")
    }

    component IconAction: Rectangle {
        id: action
        property string glyph: ""
        property string tip: ""
        property bool hot: false
        signal clicked()
        width: 28
        height: 28
        radius: 14
        color: hot ? Qt.alpha("#ff4730", 0.2)
             : area.containsMouse ? Qt.alpha(sec.text.primary, 0.1) : "transparent"
        Text {
            anchors.centerIn: parent
            text: action.glyph
            font.family: sec.iconFont
            font.pixelSize: 12
            color: action.hot ? "#ff4730" : area.containsMouse ? sec.text.primary : sec.text.secondary
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: action.clicked()
        }
        IconTip { text: action.tip; hovered: area.containsMouse; tokens: sec.tab.tokens }
    }
}
