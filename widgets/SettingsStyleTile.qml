import QtQuick
import qs.theme
import qs.widgets

// Mosaico para elegir el estilo de las barras de nivel (Llama, Pulsar, Cometa, Estándar).
// Muestra una barra real en su propio estilo. Teclado igual que SettingsTile:
// solo el mosaico elegido de la fila entra en el recorrido; ◀ ▶ eligen el vecino.
Column {
    id: root

    property string label: ""
    property string styleId: "flame"
    property bool active: false
    // Marca para encontrar los mosaicos hermanos de la fila (la usa SettingsWindow)
    readonly property bool isTile: true
    property bool kbNav: root.active
    signal picked()

    spacing: Theme.spacing.sm

    function neighbor(dir) {
        const sibs = root.parent ? root.parent.children : [];
        const tiles = [];
        for (let i = 0; i < sibs.length; ++i) {
            if (sibs[i].isTile === true) tiles.push(sibs[i]);
        }
        const i = tiles.indexOf(root);
        const n = i + dir;
        return (i >= 0 && n >= 0 && n < tiles.length) ? tiles[n] : null;
    }

    function go(dir) {
        const n = root.neighbor(dir);
        if (!n) return;
        n.forceActiveFocus();
        n.picked();
    }

    Keys.onLeftPressed: root.go(-1)
    Keys.onRightPressed: root.go(1)
    Keys.onReturnPressed: root.picked()
    Keys.onEnterPressed: root.picked()
    Keys.onSpacePressed: root.picked()

    Rectangle {
        width: root.width
        height: 72
        radius: Theme.radius.lg
        color: Theme.alpha(Theme.primary, 0.08)
        border.width: root.active ? 3 : 1
        border.color: root.active || mouse.containsMouse ? Theme.primary : Theme.alpha(Theme.primary, 0.25)

        RyuLevelBar {
            anchors.verticalCenter: parent.verticalCenter
            x: Theme.spacing.md
            width: parent.width - 2 * Theme.spacing.md
            value: 0.65
            interactive: false
            wheelEnabled: false
            alwaysSparks: true
            calm: true
            engaged: mouse.containsMouse
            styleOverride: root.styleId
        }

        // Anillo de foco (teclado)
        Rectangle {
            anchors.fill: parent
            anchors.margins: -5
            radius: Theme.radius.lg + 4
            color: "transparent"
            border.width: 2
            border.color: Theme.surfaceText
            visible: root.activeFocus
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.forceActiveFocus();
                root.picked();
            }
        }
    }

    RyuText {
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.label
        color: root.active ? Theme.primary : Theme.surfaceText
        size: Theme.font.md
    }
}
