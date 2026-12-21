import QtQuick
import Quickshell
import Quickshell.Wayland

// ============================================================
//  Tatsu · Franja invisible de reserva
//  Le dice a KWin cuánto espacio dejar libre en un borde,
//  para que las ventanas no queden debajo del marco.
//  No dibuja nada y deja pasar los clics.
// ============================================================

PanelWindow {
    id: root

    property string edge: "top"     // top | bottom | left | right
    property int size: 6

    readonly property bool horizontal: edge === "top" || edge === "bottom"

    anchors {
        top: root.edge !== "bottom"
        bottom: root.edge !== "top"
        left: root.edge !== "right"
        right: root.edge !== "left"
    }

    implicitHeight: root.horizontal ? root.size : 1
    implicitWidth: root.horizontal ? 1 : root.size
    exclusiveZone: root.size
    color: "transparent"
    mask: Region {}

    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Bottom
}