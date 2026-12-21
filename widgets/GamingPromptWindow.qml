import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Ventana de preguntas del Modo Gaming (4.21b)
//  Mouse, teclado (flechas, Enter, Esc) y control.
// ============================================================
PanelWindow {
    id: root

    readonly property bool shown: GamingPrompts.kind !== ""
    screen: Quickshell.screens.find(s => s.name === GamingPrompts.screenName) ?? Quickshell.screens[0]

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: root.shown
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "ryu-gaming-prompt"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: root.shown && Theme.blurStrength > 0 ? veilRegion : null
    Region {
        id: veilRegion
        item: veil
    }

    onShownChanged: if (root.shown) keys.forceActiveFocus()

    readonly property var names: ({ "steam": "Steam", "heroic": "Heroic", "heronite": "Heronite" })

    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            const k = event.key;
            if (k === Qt.Key_Escape) GamingPrompts.cancel();
            else if (k === Qt.Key_Left || k === Qt.Key_Up || k === Qt.Key_Backtab) GamingPrompts.move(-1);
            else if (k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Tab) GamingPrompts.move(1);
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space)
                GamingPrompts.activate(GamingPrompts.focusIndex);
            event.accepted = true;
        }

        Rectangle {
            id: veil
            anchors.fill: parent
            color: Theme.alpha(Theme.background, 0.6)
        }
        // Clic afuera = cerrar
        MouseArea {
            anchors.fill: parent
            onClicked: GamingPrompts.cancel()
        }

        Rectangle {
            anchors.centerIn: parent
            width: 520
            height: box.height + 2 * Theme.spacing.xl
            radius: Theme.radius.xl
            color: Theme.surfaceContainerHigh
            border.width: 1
            border.color: Theme.primary

            MouseArea { anchors.fill: parent }

            Column {
                id: box
                x: Theme.spacing.xl
                y: Theme.spacing.xl
                width: parent.width - 2 * Theme.spacing.xl
                spacing: Theme.spacing.lg

                RyuText {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: GamingPrompts.kind === "control" ? "¿Usar este control para el Modo Gaming?"
                    : GamingPrompts.kind === "launcher" ? "¿Qué lanzador quieres por defecto?"
                    : "¿Salir del Modo Gaming o seguir?"
                    color: Theme.surfaceText
                    size: Theme.font.lg
                    weight: Theme.font.bold
                }

                RyuText {
                    visible: GamingPrompts.kind === "control"
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: GamingPrompts.padName
                    color: Theme.surfaceVariantText
                    size: Theme.font.md
                }

                // Interruptores de lanzador
                Repeater {
                    model: GamingPrompts.kind === "launcher" ? GamingPrompts.launchers : []

                    Item {
                        id: row
                        required property string modelData
                        required property int index

                        width: box.width
                        height: 40

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius.md
                            color: Theme.alpha(Theme.primary, GamingPrompts.focusIndex === row.index ? 0.18 : 0)
                        }
                        RyuText {
                            x: Theme.spacing.md
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.names[row.modelData]
                            color: Theme.surfaceText
                            size: Theme.font.md
                        }
                        RyuSwitch {
                            x: parent.width - width - Theme.spacing.md
                            anchors.verticalCenter: parent.verticalCenter
                            checked: GameSettings.launcher === row.modelData
                            onToggled: GamingPrompts.activate(row.index)
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.spacing.lg

                    Repeater {
                        model: GamingPrompts.kind === "launcher" ? ["Listo"] : GamingPrompts.options

                        SettingsButton {
                            required property string modelData
                            required property int index
                            readonly property int place: GamingPrompts.kind === "launcher" ? GamingPrompts.launchers.length : index

                            label: modelData
                            primary: GamingPrompts.focusIndex === place
                            marked: GamingPrompts.focusIndex === place
                            onClicked: GamingPrompts.activate(place)
                        }
                    }
                }

                RyuText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: GamingPrompts.kind === "exit" ? "Sigue solo en " + GamingPrompts.seconds + " s"
                    : "Se cierra en " + GamingPrompts.seconds + " s"
                    color: Theme.surfaceVariantText
                    size: Theme.font.sm
                }
            }
        }
    }
}
