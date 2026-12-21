pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Rueda del dragón (menú de apagado)
//  Pantalla completa sobre el fondo. Los botones brotan en
//  espiral desde el logo; al cerrar, al revés.
//  Mouse, flechas + Enter, Esc o clic fuera para cancelar.
// ============================================================

PanelWindow {
    id: root

    screen: Quickshell.screens.find(s => s.name === Power.screenName) ?? Quickshell.screens[0]

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Power.shown || root.time > 0

    // "dock": KWin lo trata como panel y no cancela "mostrar escritorio"
    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Power.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Desenfoque del fondo detrás del velo (ajuste Desenfoque)
    BackgroundEffect.blurRegion: root.time > 0 && Theme.blurStrength > 0 ? veilRegion : null
    Region {
        id: veilRegion
        item: veil
    }

    // Medidas proporcionales a la pantalla
    readonly property real u: Math.min(root.width, root.height) / 1440

    readonly property var options: [
        { action: "shutdown", label: "Apagar", icon: 0xF0425 },
        { action: "reboot", label: "Reiniciar", icon: 0xF0709 },
        { action: "suspend", label: "Suspender", icon: 0xF0904 },
        { action: "hibernate", label: "Hibernar", icon: 0xF0717 },
        { action: "logout", label: "Cerrar sesión", icon: 0xF0343 },
        { action: "lock", label: "Bloquear", icon: 0xF033E }
    ]

    property int selected: -1

    // ---------- Animación (en segundos de la espiral) ----------
    readonly property real total: 0.95
    property real time: 0
    readonly property real fade: Math.min(1, root.time / 0.5)

    NumberAnimation {
        id: anim
        target: root
        property: "time"
        onFinished: if (!Power.shown) Power.execute()
    }

    Connections {
        target: Power
        function onShownChanged() {
            anim.stop();
            anim.to = Power.shown ? root.total : 0;
            anim.duration = Math.max(1, Math.round(Math.abs(anim.to - root.time) * (Power.shown ? 1000 : 600)));
            anim.start();
            if (Power.shown) {
                root.selected = -1;
                keys.forceActiveFocus();
            }
        }
    }

    // ---------- Teclado ----------
    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            const n = root.options.length;
            if (event.key === Qt.Key_Escape)
                Power.close();
            else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down)
                root.selected = (root.selected + 1) % n;
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up)
                root.selected = root.selected <= 0 ? n - 1 : root.selected - 1;
            else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && root.selected >= 0)
                Power.run(root.options[root.selected].action);
            event.accepted = true;
        }
    }

    // ---------- Velo sobre el fondo ----------
    Rectangle {
        id: veil
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.55)
        opacity: root.fade
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Power.close()
    }

    // ---------- Logo ----------
    Image {
        anchors.centerIn: parent
        width: 280 * root.u
        height: width
        source: "file://" + Quickshell.shellDir + "/assets/logo/ryu-logo.png"
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        opacity: root.fade
    }

    // ---------- Botones ----------
    Repeater {
        model: root.options

        Item {
            id: button

            required property var modelData
            required property int index

            readonly property bool current: root.selected === button.index
            readonly property bool pendingTask: button.modelData.action === "hibernate"

            // Avance propio: cada botón sale 0,07 s después del anterior
            readonly property real p: 1 - Math.pow(1 - Math.max(0, Math.min(1, (root.time - button.index * 0.07) / 0.6)), 3)
            readonly property real angle: -Math.PI / 2 + button.index * Math.PI / 3 - (1 - button.p) * 2
            readonly property real distance: 380 * root.u * button.p

            width: 170 * root.u
            height: width
            x: root.width / 2 + button.distance * Math.cos(button.angle) - width / 2
            y: root.height / 2 + button.distance * Math.sin(button.angle) - height / 2
            scale: (0.3 + 0.7 * button.p) * (button.current ? 1.1 : 1)
            opacity: button.p

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: Theme.primary
                    strokeWidth: Math.max(1, 3 * root.u)
                    fillColor: button.current ? Theme.primary : Theme.panelBackground

                    PathPolyline {
                        path: {
                            const r = button.width / 2 - 3 * root.u;
                            const c = button.width / 2;
                            const points = [];
                            for (let k = 0; k <= 6; k++) {
                                const a = Math.PI / 3 * k + Math.PI / 6;
                                points.push(Qt.point(c + r * Math.cos(a), c + r * Math.sin(a)));
                            }
                            return points;
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: String.fromCodePoint(button.modelData.icon)
                font.family: Theme.font.icons
                font.pixelSize: Math.max(1, Math.round(68 * root.u))
                color: button.current ? Theme.primaryText : Theme.surfaceText
                opacity: button.pendingTask ? 0.45 : 1
            }

            RyuText {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.bottom
                anchors.topMargin: 6 * root.u
                text: button.pendingTask && button.current ? "Hibernar (pendiente)" : button.modelData.label
                size: Math.max(11, Math.round(26 * root.u))
                color: Theme.clockText
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: root.selected = button.index
                onExited: if (root.selected === button.index) root.selected = -1
                onClicked: Power.run(button.modelData.action)
            }
        }
    }
}
