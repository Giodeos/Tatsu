import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

PanelWindow {
    id: root

    // ── Pantalla donde aparece (la que tiene el foco/mouse) ─────────────
    readonly property var scr: Quickshell.screens.find(s => s.name === Displays.screenName) ?? Quickshell.screens[0]
    screen: scr

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: Displays.shown || root.t > 0
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "dock"    // con otro nombre, Krohnkite la trata como ventana y la corre
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Displays.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Desenfoque del fondo detrás del velo (ajuste Desenfoque)
    BackgroundEffect.blurRegion: root.t > 0 && Theme.blurStrength > 0 ? veilRegion : null
    Region {
        id: veilRegion
        item: veil
    }

    // ── Opciones (universales: nombres salen del EDID) ──────────────────
    readonly property var p: Displays.primary
    readonly property var o: Displays.other
    readonly property bool ready: !Displays.message && p && o && p.label !== undefined && o.label !== undefined

    readonly property var options: !ready ? [] : [
        { label: "Solo " + p.label, kind: "single-left", action: "only-primary", desc: "Usar solo " + p.label },
        { label: "Solo " + o.label, kind: "single-right", action: "only-other", desc: "Usar solo " + o.label },
        { label: "Duplicar", kind: "duplicate", action: "mirror", desc: "Duplicar " + p.label + " en " + o.label },
        { label: o.label + " izquierda", kind: "extend-left", action: "left", desc: o.label + " a la izquierda de " + p.label },
        { label: o.label + " derecha", kind: "extend-right", action: "right", desc: o.label + " a la derecha de " + p.label },
        { label: "Cancelar", kind: "cancel", action: "cancel", desc: "Cerrar sin cambios" }
    ]

    readonly property int n: options.length
    readonly property real mid: (n - 1) / 2
    readonly property real u: Math.min(Math.min(width, height) / 1440, width * 0.92 / (Math.max(n - 1, 0) * 200 + 152))
    readonly property real rowY: height / 2 - 30 * u

    property int sel: -1
    property real t: 0

    function runIndex(i) {
        if (i >= 0 && i < options.length)
            Displays.run(options[i].action)
    }

    // ── Animación de entrada / salida ───────────────────────────────────
    NumberAnimation {
        id: anim
        target: root
        property: "t"
        easing.type: Easing.Linear
        onFinished: if (!Displays.shown) Displays.execute()
    }

    Connections {
        target: Displays
        function onShownChanged() {
            anim.stop()
            anim.duration = Displays.shown ? 800 : 600
            anim.to = Displays.shown ? 1 : 0
            anim.start()
            root.sel = -1
            if (Displays.shown) {
                keys.forceActiveFocus()
            }
        }
    }

    // ── Iconos ──────────────────────────────────────────────────────────
    // ── Contenido ───────────────────────────────────────────────────────
    Item {
        id: keys
        anchors.fill: parent
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                Displays.close()
            } else if (event.key === Qt.Key_Right) {
                if (root.n > 0) root.sel = (root.sel + 1) % root.n
            } else if (event.key === Qt.Key_Left) {
                if (root.n > 0) root.sel = root.sel < 0 ? root.n - 1 : (root.sel - 1 + root.n) % root.n
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.runIndex(root.sel)
            } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                root.runIndex(event.key - Qt.Key_1)
            }
        }

        // velo
        Rectangle {
            id: veil
            anchors.fill: parent
            color: Theme.alpha(Theme.background, 0.6)
            opacity: Math.min(1, root.t * 3)
        }

        // clic afuera = cerrar
        MouseArea {
            anchors.fill: parent
            onClicked: Displays.close()
        }

        // mensaje (menos de 2 pantallas)
        RyuText {
            visible: root.n === 0
            anchors.centerIn: parent
            text: Displays.message
            color: Theme.surfaceText
            size: 30 * root.u
            opacity: Math.min(1, root.t * 3)
        }

        // hexágonos
        Repeater {
            model: root.options

            delegate: Item {
                id: card
                required property var modelData
                required property int index

                readonly property real prog: Math.min(1, Math.max(0, (root.t * 0.8 - index * 0.06) / 0.45))
                readonly property real e: 1 - Math.pow(1 - prog, 3)
                readonly property bool active: root.sel === index

                width: 152 * root.u
                height: 176 * root.u
                x: root.width / 2 - root.mid * 200 * root.u + index * 200 * root.u * e - width / 2
                y: root.rowY - height / 2
                scale: e
                z: 10 - index
                opacity: e

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: card.active ? Theme.alpha(Theme.primary, 0.12) : "transparent"
                        strokeWidth: 26 * root.u
                        fillColor: "transparent"
                        joinStyle: ShapePath.RoundJoin
                        startX: card.width / 2
                        startY: 0
                        PathLine { x: card.width; y: card.height * 0.25 }
                        PathLine { x: card.width; y: card.height * 0.75 }
                        PathLine { x: card.width / 2; y: card.height }
                        PathLine { x: 0; y: card.height * 0.75 }
                        PathLine { x: 0; y: card.height * 0.25 }
                        PathLine { x: card.width / 2; y: 0 }
                    }
                    ShapePath {
                        strokeColor: card.active ? Theme.alpha(Theme.primary, 0.22) : "transparent"
                        strokeWidth: 16 * root.u
                        fillColor: "transparent"
                        joinStyle: ShapePath.RoundJoin
                        startX: card.width / 2
                        startY: 0
                        PathLine { x: card.width; y: card.height * 0.25 }
                        PathLine { x: card.width; y: card.height * 0.75 }
                        PathLine { x: card.width / 2; y: card.height }
                        PathLine { x: 0; y: card.height * 0.75 }
                        PathLine { x: 0; y: card.height * 0.25 }
                        PathLine { x: card.width / 2; y: 0 }
                    }
                    ShapePath {
                        strokeColor: card.active ? Theme.alpha(Theme.primary, 0.4) : "transparent"
                        strokeWidth: 9 * root.u
                        fillColor: "transparent"
                        joinStyle: ShapePath.RoundJoin
                        startX: card.width / 2
                        startY: 0
                        PathLine { x: card.width; y: card.height * 0.25 }
                        PathLine { x: card.width; y: card.height * 0.75 }
                        PathLine { x: card.width / 2; y: card.height }
                        PathLine { x: 0; y: card.height * 0.75 }
                        PathLine { x: 0; y: card.height * 0.25 }
                        PathLine { x: card.width / 2; y: 0 }
                    }
                    ShapePath {
                        strokeColor: Theme.primary
                        strokeWidth: (card.active ? 4 : 3) * root.u
                        fillColor: card.active ? Qt.tint(Theme.panelBackground, Theme.alpha(Theme.primary, 0.28)) : Theme.panelBackground
                        joinStyle: ShapePath.RoundJoin
                        startX: card.width / 2
                        startY: 0
                        PathLine { x: card.width; y: card.height * 0.25 }
                        PathLine { x: card.width; y: card.height * 0.75 }
                        PathLine { x: card.width / 2; y: card.height }
                        PathLine { x: 0; y: card.height * 0.75 }
                        PathLine { x: 0; y: card.height * 0.25 }
                        PathLine { x: card.width / 2; y: 0 }
                    }
                }

                Component {
                    id: icSingle
                    DisplayIcon {
                        unit: root.u
                        backOn: card.modelData.kind !== "single-left"
                        frontOn: card.modelData.kind !== "single-right"
                    }
                }
                Component {
                    id: icExt
                    DisplayExtendIcon {
                        unit: root.u
                        toLeft: card.modelData.kind === "extend-left"
                    }
                }
                Component {
                    id: icCancel
                    DisplayIcon { unit: root.u; cancel: true }
                }

                Loader {
                    anchors.centerIn: parent
                    sourceComponent: {
                        const k = card.modelData.kind
                        if (k === "extend-left" || k === "extend-right") return icExt
                        if (k === "cancel") return icCancel
                        return icSingle
                    }
                }

                RyuText {
                    x: (card.width - width) / 2
                    y: card.height + 14 * root.u
                    width: 200 * root.u
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: card.modelData.label
                    color: card.active ? Theme.primary : Theme.surfaceText
                    size: 22 * root.u
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: Displays.shown
                    onEntered: root.sel = card.index
                    onClicked: root.runIndex(card.index)
                }
            }
        }
    }
}
