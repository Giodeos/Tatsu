import QtQuick
import qs.theme
import qs.services

// Tatsu · Campo de texto del gestor de atajos
Rectangle {
    id: root

    property alias text: input.text
    property alias input: input
    property string hint: ""
    property real u: 1
    signal edited

    height: 50 * root.u
    radius: 14 * root.u
    color: Theme.alpha(Theme.shadow, 0.22)
    border.width: 1
    border.color: input.activeFocus ? Theme.alpha(Theme.primary, 0.75) : Theme.alpha(Theme.clockText, 0.12)

    RyuText {
        id: hintText
        visible: input.text === ""
        x: 18 * root.u
        anchors.verticalCenter: parent.verticalCenter
        text: root.hint
        size: Math.max(11, Math.round(19 * root.u))
        color: Theme.alpha(Theme.clockText, 0.4)
    }

    TextInput {
        id: input
        anchors.fill: parent
        anchors.leftMargin: 18 * root.u
        anchors.rightMargin: 18 * root.u
        verticalAlignment: TextInput.AlignVCenter
        clip: true
        selectByMouse: true
        color: Theme.clockText
        selectionColor: Theme.alpha(Theme.primary, 0.5)
        font.family: hintText.font.family
        font.pixelSize: hintText.font.pixelSize
        onTextEdited: root.edited()
    }
}
