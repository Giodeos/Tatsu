import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Aviso en pantalla (diseños flotantes Nagare, Shima, Tama)
//  Capa transparente que ocupa el espacio libre de la pantalla
//  (KDE le descuenta la barra), como los globos de notificación.
//  Lateral y centrado en alto, separado bar.gap del borde:
//    barra arriba, abajo o izquierda → lado DERECHO
//    barra derecha                   → lado IZQUIERDO
//  Entra deslizándose desde el borde y se forma con hexágonos
//  (más rápido que los paneles); sale igual, al revés.
//  Solo la tarjeta recibe el mouse (rueda, clic, quedarse).
// ============================================================

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property int gap: Theme.size.barGap
    readonly property int pad: Theme.spacing.md
    readonly property bool onLeft: Theme.barPosition === "right"
    readonly property int slide: 24

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    visible: Osd.shown || root.form > 0

    mask: Region { item: Osd.shown ? card : noInput }
    Item { id: noInput; width: 0; height: 0 }

    WlrLayershell.namespace: "ryu-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Component.onDestruction: Osd.hovered = false

    // ---------- Formación: 0 = nada · 1 = formado ----------
    property real form: 0
    readonly property real reveal: Math.max(0, Math.min(1, (root.form - 0.3) / 0.5))

    NumberAnimation {
        id: formAnim
        target: root
        property: "form"
        easing.type: Easing.Linear
    }

    Connections {
        target: Osd
        function onShownChanged() {
            const open = Osd.shown;
            formAnim.stop();
            formAnim.to = open ? 1 : 0;
            formAnim.duration = Math.max(1, Math.round(Math.abs(formAnim.to - root.form) * (open ? 600 : 400)));
            formAnim.start();
        }
    }

    // ---------- Tarjeta ----------
    Item {
        id: card

        width: page.implicitWidth + root.pad * 2
        height: page.implicitHeight + root.pad * 2

        // Deslizamiento desde el borde
        readonly property real offset: (1 - root.reveal) * root.slide
        x: Math.round(root.onLeft ? root.gap - card.offset : root.width - root.gap - card.width + card.offset)
        y: Math.round((root.height - card.height) / 2)

        HoverHandler {
            onHoveredChanged: Osd.hovered = hovered
        }

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg
            color: Theme.panelBackground
            border.width: Theme.borderWidth
            border.color: Theme.barBorder
            opacity: root.reveal
        }

        OsdPage {
            id: page
            x: root.pad
            y: root.pad
            opacity: root.reveal
        }

        // Onda desde el centro del lado del borde
        HexForm {
            anchors.fill: parent
            form: root.form
            s: 26
            ox: root.onLeft ? 0 : width
            oy: height / 2
        }
    }
}
