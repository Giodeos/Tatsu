import QtQuick
import qs.theme
import qs.services

// Tatsu · Botón redondeado del gestor de atajos
Rectangle {
    id: root

    property string label: ""
    property real u: 1
    property bool on: false          // elegido o principal
    property bool usable: true
    property bool marked: false      // resaltado por el teclado
    readonly property bool lit: root.marked || root.activeFocus
    signal clicked

    height: 40 * root.u
    width: text.implicitWidth + 30 * root.u
    radius: height / 2
    opacity: root.usable ? 1 : 0.4
    color: root.on ? Theme.alpha(Theme.primary, 0.34)
    : Theme.alpha(Theme.clockText, area.containsMouse ? 0.16 : 0.08)
    border.width: root.lit ? 3 : 1
    border.color: root.lit ? Theme.clockText : root.on ? Theme.alpha(Theme.primary, 0.75) : Theme.alpha(Theme.clockText, 0.12)

    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Space) return;
        event.accepted = true;
        if (root.usable && !event.isAutoRepeat) root.clicked();
    }

    RyuText {
        id: text
        anchors.centerIn: parent
        text: root.label
        size: Math.max(11, Math.round(17 * root.u))
        weight: root.on ? 700 : 500
        color: Theme.clockText
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: if (root.usable) root.clicked()
    }
}
