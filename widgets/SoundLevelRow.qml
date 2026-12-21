import QtQuick
import Quickshell.Services.Pipewire
import qs.theme

// ============================================================
//  Tatsu · Fila de nivel de sonido (pestaña Sonido)
//    ícono + nombre ............ %   (NumStyle.level)
//    barra de nivel (RyuLevelBar)
//  Sirve para la salida, cada app y la entrada (micrófono).
//  · Arrastre, clic o rueda en la barra → volumen.
//  · Clic en el ícono → iconTapped() (silencio).
// ============================================================

Column {
    id: lrow

    property PwNode node: null
    property color tint: Theme.primary
    property int glyph: 0               // glifo (salida, entrada)
    property string iconSource: ""      // o ícono de la app
    property string name: ""
    signal iconTapped()

    readonly property bool ready: lrow.node !== null && lrow.node.audio !== null
    readonly property bool muted: lrow.ready && lrow.node.audio.muted
    readonly property real value: lrow.ready ? Math.min(1, lrow.node.audio.volume) : 0

    function setLevel(v) {
        if (!lrow.ready) return;
        const lv = Math.max(0, Math.min(1, v));
        lrow.node.audio.volume = Math.round(lv * 100) / 100;
        if (lv > 0 && lrow.node.audio.muted) lrow.node.audio.muted = false;
    }

    width: parent ? parent.width : 200
    spacing: Theme.spacing.xs

    // ---------- Ícono · nombre · % ----------
    Item {
        width: parent.width
        height: Math.max(rowPct.implicitHeight, 20)

        // Ícono
        Item {
            id: rowIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            opacity: lrow.muted ? 0.35 : 1

            Text {
                anchors.centerIn: parent
                visible: lrow.iconSource === ""
                text: String.fromCodePoint(lrow.glyph)
                font.family: Theme.font.icons
                font.pixelSize: 16
                color: lrow.tint
            }

            Image {
                anchors.fill: parent
                visible: lrow.iconSource !== ""
                source: lrow.iconSource
                sourceSize.width: 64
                sourceSize.height: 64
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: lrow.iconTapped() }
        }

        // Nombre
        RyuText {
            anchors.left: rowIcon.right
            anchors.leftMargin: 8
            anchors.right: rowPct.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: lrow.name
            size: Theme.font.sm
            color: Theme.surfaceText
        }

        // Porcentaje
        Text {
            id: rowPct
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: lrow.muted ? "Silencio" : Math.round(lrow.value * 100) + "%"
            font.family: NumStyle.family
            font.pixelSize: NumStyle.level.size
            font.weight: NumStyle.level.weight
            color: lrow.tint
        }
    }

    // ---------- Barra ----------
    RyuLevelBar {
        width: parent.width
        height: 18
        value: lrow.value
        tint: lrow.tint
        muted: lrow.muted
        onDragged: v => lrow.setLevel(v)
        onCommitted: v => lrow.setLevel(v)
    }
}
