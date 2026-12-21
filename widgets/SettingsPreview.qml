import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Simulación de la barra
//  Una pantalla en pequeño con el fondo actual y la barra con
//  el diseño, la posición, el motivo, el tinte y la opacidad.
//  Se dibuja a tamaño "virtual" y se reduce.
// ============================================================

Item {
    id: root

    property string design: "ryuketsu"
    property string position: "top"
    property real virtualWidth: 1280

    // Muestra lo elegido en Ajustes, aunque aún no se haya aplicado
    readonly property color barColor: SettingsPanel.barColor
    readonly property int line: SettingsPanel.surfaceStyle === "modern" ? 2 : 1

    readonly property bool vertical: position === "left" || position === "right"
    readonly property int thick: SettingsPanel.barHeight
    readonly property int gap: SettingsPanel.barGap
    // Escritorios de la primera pantalla (con una sola, los de "Cuántos se ven")
    readonly property int deskCount: SettingsPanel.wsScreens.length > 1
        ? SettingsPanel.wsCount(SettingsPanel.wsScreens[0]) : SettingsPanel.wsAlwaysVisible

    clip: true

    function asset(name) {
        return Quickshell.shellDir + "/assets/workspaces/" + name;
    }
    FileView { id: head; path: root.asset("ryu-dragon-head.svg"); blockLoading: true }
    FileView { id: flame; path: root.asset("ryu-flame.svg"); blockLoading: true }
    FileView { id: skull; path: root.asset("ryu-skull.svg"); blockLoading: true }

    Item {
        id: screen
        width: root.virtualWidth
        height: Math.round(root.virtualWidth * 9 / 16)
        scale: root.width / root.virtualWidth
        transformOrigin: Item.TopLeft

        Rectangle { anchors.fill: parent; color: Theme.surfaceContainerHigh }

        Image {
            anchors.fill: parent
            source: Wallpapers.imageUrl(Wallpapers.current)
            sourceSize.width: 1280
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        // ---------- Ryūketsu: marco que delinea la pantalla ----------
        Shape {
            id: frame
            anchors.fill: parent
            visible: root.design === "ryuketsu"
            preferredRendererType: Shape.CurveRenderer

            readonly property int t: SettingsPanel.frameThickness
            readonly property real l: root.position === "left" ? root.thick : t
            readonly property real r: width - (root.position === "right" ? root.thick : t)
            readonly property real u: root.position === "top" ? root.thick : t
            readonly property real d: height - (root.position === "bottom" ? root.thick : t)
            readonly property int c: Theme.radius.xl
            readonly property string inner: "M " + (l + c) + " " + u + " H " + (r - c)
            + " Q " + r + " " + u + " " + r + " " + (u + c) + " V " + (d - c)
            + " Q " + r + " " + d + " " + (r - c) + " " + d + " H " + (l + c)
            + " Q " + l + " " + d + " " + l + " " + (d - c) + " V " + (u + c)
            + " Q " + l + " " + u + " " + (l + c) + " " + u + " Z"

            ShapePath {
                fillColor: root.barColor
                fillRule: ShapePath.OddEvenFill
                strokeColor: "transparent"
                PathSvg { path: "M 0 0 H " + frame.width + " V " + frame.height + " H 0 Z " + frame.inner }
            }
            ShapePath {
                fillColor: "transparent"
                strokeColor: Theme.barBorder
                strokeWidth: root.line
                PathSvg { path: frame.inner }
            }
        }

        // ---------- Zona de la barra ----------
        Item {
            id: area
            readonly property bool framed: root.design === "ryuketsu"
            readonly property int m: framed ? 0 : root.gap
            readonly property real length: (root.vertical ? screen.height : screen.width) - 2 * m
            // Tama solo ocupa lo que necesita
            readonly property real used: root.design === "tama" ? Math.min(length, root.vertical ? 520 : 680) : length

            width: root.vertical ? root.thick : used
            height: root.vertical ? used : root.thick
            x: root.position === "right" ? screen.width - width - m
            : (root.position === "left" ? m : (screen.width - width) / 2)
            y: root.position === "bottom" ? screen.height - height - m
            : (root.position === "top" ? m : (screen.height - height) / 2)

            // Nagare y Tama: un solo cuerpo
            Rectangle {
                anchors.fill: parent
                visible: root.design === "nagare" || root.design === "tama"
                radius: Theme.radius.lg
                color: root.barColor
                border.width: root.line
                border.color: Theme.barBorder
            }

            // ----- Escritorios -----
            Rectangle {
                id: startBox
                readonly property real len: (root.vertical ? icons.height : icons.width) + 2 * Theme.spacing.md
                width: root.vertical ? root.thick : len
                height: root.vertical ? len : root.thick
                radius: root.thick / 2
                color: root.design === "shima" ? root.barColor : "transparent"
                border.width: root.design === "shima" ? root.line : 0
                border.color: Theme.barBorder

                Grid {
                    id: icons
                    anchors.centerIn: parent
                    columns: root.vertical ? 1 : root.deskCount
                    spacing: Theme.spacing.sm
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter

                    Repeater {
                        model: root.deskCount
                        WorkspaceIcon {
                            required property int index
                            number: index + 1
                            size: SettingsPanel.motifIconSize
                            motif: SettingsPanel.motif
                            role: index === 1 ? "active" : (index < 1 ? "before" : "after")
                            occupied: index < 3
                            headTemplate: head.text()
                            flameTemplate: flame.text()
                            skullTemplate: skull.text()
                        }
                    }
                }
            }

            // ----- Reloj -----
            Rectangle {
                anchors.centerIn: parent
                readonly property real len: (root.vertical ? time.height : time.width) + 2 * Theme.spacing.lg
                width: root.vertical ? root.thick : len
                height: root.vertical ? len : root.thick
                radius: root.thick / 2
                color: root.design === "shima" ? root.barColor : "transparent"
                border.width: root.design === "shima" ? root.line : 0
                border.color: Theme.barBorder

                Text {
                    id: time
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    text: root.vertical ? "09\n47" : (root.design === "tama" ? "09:47\nLun 7 Dic" : "09:47 p.m. · Lun 7 Dic")
                    color: Theme.clockText
                    font.family: Theme.font.clock
                    font.pixelSize: root.design === "tama" && !root.vertical ? Theme.font.sm : Theme.font.lg
                }
            }

            // ----- Sistema -----
            Rectangle {
                readonly property real len: (root.vertical ? system.height : system.width) + 2 * Theme.spacing.md
                width: root.vertical ? root.thick : len
                height: root.vertical ? len : root.thick
                x: area.width - width
                y: area.height - height
                radius: root.thick / 2
                color: root.design === "shima" ? root.barColor : "transparent"
                border.width: root.design === "shima" ? root.line : 0
                border.color: Theme.barBorder

                Grid {
                    id: system
                    anchors.centerIn: parent
                    columns: root.vertical ? 1 : 5
                    spacing: Theme.spacing.md
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter

                    Repeater {
                        model: [0xF0430, 0xF057E, 0xF00AF, 0xF0317]
                        Text {
                            required property int modelData
                            text: String.fromCodePoint(modelData)
                            color: Theme.primary
                            font.family: Theme.font.icons
                            font.pixelSize: SettingsPanel.systemIconSize - 4
                        }
                    }
                    Image {
                        width: SettingsPanel.systemIconSize
                        height: SettingsPanel.systemIconSize
                        sourceSize.width: 75
                        sourceSize.height: 75
                        source: "file://" + Quickshell.shellDir + "/assets/logo/ryu-logo.png"
                    }
                }
            }
        }
    }
}
