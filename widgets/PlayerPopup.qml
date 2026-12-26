import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Reproductor (diseños flotantes Nagare, Shima, Tama) (4.12)
//  Dos capas:
//    · franja invisible en el borde, al centro, que lo abre
//    · panel flotante que se forma con hexágonos
//  Lado: barra arriba → abajo · barra abajo → arriba ·
//        barra a un lado → abajo
// ============================================================

Scope {
    id: root

    required property var modelData

    readonly property bool onTop: Theme.barPosition === "bottom"
    readonly property int gap: Theme.size.barGap
    readonly property int pad: Theme.spacing.lg

    property bool shown: false
    property bool pinned: false
    property bool edgeHovered: false
    property bool cardHovered: false
    property bool bridgeHovered: false
    readonly property bool wanted: root.edgeHovered || root.cardHovered || root.bridgeHovered || root.pinned || page.dragging

    onWantedChanged: {
        if (root.wanted) {
            closeTimer.stop();
            if (!root.shown) openTimer.restart();
        } else {
            openTimer.stop();
            closeTimer.restart();
        }
    }

    // Espera corta: evita abrirlo al pasar de largo
    Timer {
        id: openTimer
        interval: 150
        onTriggered: root.shown = true
    }
    Timer {
        id: closeTimer
        interval: 350
        onTriggered: root.shown = false
    }

    // ---------- Formación: 0 = nada · 1 = formado ----------
    property real form: 0
    readonly property real reveal: Math.max(0, Math.min(1, (root.form - 0.35) / 0.45))

    NumberAnimation {
        id: formAnim
        target: root
        property: "form"
        easing.type: Easing.Linear
    }

    onShownChanged: {
        if (root.shown) PanelLog.note("Reproductor");   // vigía (5.7)
        formAnim.stop();
        formAnim.to = root.shown ? 1 : 0;
        formAnim.duration = Math.max(1, Math.round(Math.abs(formAnim.to - root.form) * (root.shown ? 1500 : 700)));
        formAnim.start();
    }

    // ---------- Franja del borde ----------
    PanelWindow {
        screen: root.modelData

        anchors {
            top: root.onTop
            bottom: !root.onTop
        }

        implicitWidth: 460
        implicitHeight: 2
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        WlrLayershell.namespace: "ryu-player-edge"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Item {
            anchors.fill: parent
            HoverHandler { onHoveredChanged: root.edgeHovered = hovered }
        }
    }

    // ---------- Panel ----------
    PanelWindow {
        id: win
        screen: root.modelData

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        color: "transparent"
        visible: root.shown || root.form > 0

        mask: Region {
            Region { item: root.shown ? card : noInput }
            Region { item: root.shown ? bridge : noInput }
        }
        Item { id: noInput; width: 0; height: 0 }

        WlrLayershell.namespace: "ryu-panel"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // Cubre el espacio entre el panel y el borde
        Item {
            id: bridge
            x: card.x
            y: root.onTop ? 0 : win.height - root.gap
            width: card.width
            height: root.gap
            HoverHandler { onHoveredChanged: root.bridgeHovered = hovered }
        }

        Item {
            id: card
            width: page.implicitWidth + root.pad * 2
            height: page.implicitHeight + root.pad * 2
            x: Math.round((win.width - width) / 2)
            y: root.onTop ? root.gap : win.height - root.gap - height

            HoverHandler { onHoveredChanged: root.cardHovered = hovered }

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.lg
                color: Theme.panelBackground
                border.width: Theme.borderWidth
                border.color: Theme.barBorder
                opacity: root.reveal
            }

            PlayerPage {
                id: page
                x: root.pad
                y: root.pad
                opacity: root.reveal
                open: root.shown
                pinned: root.pinned
                onPinToggle: root.pinned = !root.pinned
            }

            // Onda desde el centro del lado del borde
            HexForm {
                anchors.fill: parent
                form: root.form
                ox: width / 2
                oy: root.onTop ? 0 : height
            }
        }
    }
}
