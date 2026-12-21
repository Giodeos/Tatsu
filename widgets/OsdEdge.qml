import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Zona del borde que abre el aviso
//  Franja invisible, centrada en alto, en el mismo lado donde
//  sale el aviso:
//    barra arriba, abajo o izquierda → borde DERECHO
//    barra derecha                   → borde IZQUIERDO
//  Mouse quieto un instante en ella → abre el aviso.
//  Ancho: el grosor del marco (Ryūketsu) o 2 px (Nagare, Shima, Tama,
//  para no tapar las barras de desplazamiento).
//  OJO: no poner exclusiveZone aquí; anula ExclusionMode.Ignore
//  y la franja deja de quedar pegada al borde.
// ============================================================

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property bool onLeft: Theme.barPosition === "right"
    readonly property bool framed: Theme.barDesign !== "nagare"
                                   && Theme.barDesign !== "shima"
                                   && Theme.barDesign !== "tama"

    anchors {
        left: root.onLeft
        right: !root.onLeft
    }

    implicitWidth: root.framed ? Theme.size.frame : 2
    implicitHeight: 240

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "ryu-osd-edge"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Component.onDestruction: Osd.edgeHovered = false

    // Espera corta: evita abrirlo al pasar de largo
    Timer {
        id: openTimer
        interval: 150
        onTriggered: Osd.peek()
    }

    Item {
        anchors.fill: parent

        HoverHandler {
            onHoveredChanged: {
                Osd.edgeHovered = hovered;
                if (hovered) openTimer.restart();
                else openTimer.stop();
            }
        }
    }
}