// ============================================================
//  Tatsu · Base de las burbujas del dock (tooltip y menu)
//  Basado en Modules/bar/Dock/DockPopup.qml de ekremx25/quickshell
//  (licencia MIT, Copyright (c) 2026 ekremx25). Ver THIRD_PARTY.md.
//  Cambios: se quita el fondo liquid glass.
// ============================================================

import QtQuick
import Quickshell

// Ventana emergente posicionada por el compositor, sin recortarse al panel del dock
PopupWindow {
    id: popup

    required property Item anchorItem
    required property string dockPosition
    required property bool shown
    property var panel: null

    visible: shown && anchorItem !== null
    color: "transparent"
    anchor.item: anchorItem
    anchor.edges: dockPosition === "top" ? Edges.Bottom
        : dockPosition === "left" ? Edges.Right
        : dockPosition === "right" ? Edges.Left : Edges.Top
    anchor.gravity: anchor.edges
    anchor.adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
}
