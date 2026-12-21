import QtQuick
import qs.theme

// ============================================================
//  Tatsu · Interruptor (4.21b)
//  No cambia solo: quien lo usa decide "checked" al recibir
//  "toggled". Teclado: Enter o Espacio.
// ============================================================
Rectangle {
    id: root

    property bool checked: false
    property bool kbNav: true
    signal toggled()

    width: 56
    height: 30
    radius: height / 2
    opacity: root.enabled ? 1 : 0.35
    color: root.checked ? Theme.primary : Theme.alpha(Theme.primary, 0.12)
    border.width: 1
    border.color: Theme.alpha(Theme.primary, 0.5)

    Keys.onReturnPressed: root.toggled()
    Keys.onEnterPressed: root.toggled()
    Keys.onSpacePressed: root.toggled()

    Rectangle {
        width: root.height - 8
        height: width
        radius: width / 2
        y: 4
        x: root.checked ? root.width - width - 4 : 4
        color: root.checked ? Theme.primaryText : Theme.surfaceVariantText

        Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    // Anillo de foco (teclado)
    Rectangle {
        anchors.fill: parent
        anchors.margins: -4
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.surfaceText
        visible: root.activeFocus
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
