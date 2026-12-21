import QtQuick
import qs.theme

// ============================================================
//  Tatsu · Pestañas del menú del sistema (Ryūketsu)
//  Sistema · Sonido · Bluetooth · Red
//  Van del color de la barra; solo se sombrea la pestaña
//  seleccionada y la que tiene el mouse encima.
//  Horizontal: ícono + texto en fila.
//  Vertical: solo íconos, uno debajo del otro.
// ============================================================

Grid {
    id: root

    property bool vertical: false
    property string current: "pul"
    signal selected(string key)

    readonly property var tabs: [
        { key: "pul", label: "Sistema",   glyph: 0xF0430 },
        { key: "vol", label: "Sonido",    glyph: 0xF057E },
        { key: "bt",  label: "Bluetooth", glyph: 0xF00AF },
        { key: "net", label: "Red",       glyph: 0xF0317 }
    ]

    readonly property int tabLength: 96                       // ancho de cada pestaña (horizontal)
    readonly property int tabThickness: Theme.size.barHeight - 10

    rows: root.vertical ? -1 : 1
    columns: root.vertical ? 1 : -1
    spacing: Theme.spacing.xs

    Repeater {
        model: root.tabs

        delegate: Rectangle {
            id: tab

            required property var modelData
            readonly property bool isCurrent: root.current === tab.modelData.key
            readonly property color ink: tab.isCurrent ? Theme.clockText : Theme.surfaceVariantText

            width: root.vertical ? root.tabThickness : root.tabLength
            height: root.tabThickness
            radius: Theme.radius.md
            color: tab.isCurrent ? Theme.alpha(Theme.primary, 0.16)
                 : hover.hovered ? Theme.alpha(Theme.primary, 0.10)
                 : "transparent"

            Behavior on color {
                ColorAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
            }

            Row {
                anchors.centerIn: parent
                spacing: 6

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(tab.modelData.glyph)
                    font.family: Theme.font.icons
                    font.pixelSize: 16
                    color: tab.ink
                }

                RyuText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.vertical
                    text: tab.modelData.label
                    size: Theme.font.sm
                    weight: Theme.font.medium
                    color: tab.ink
                }
            }

            HoverHandler {
                id: hover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: root.selected(tab.modelData.key)
            }
        }
    }
}