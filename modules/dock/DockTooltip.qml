// ============================================================
//  Tatsu · Burbuja con el nombre de la app
//  Basado en Modules/bar/Dock/DockTooltip.qml de ekremx25/quickshell
//  (licencia MIT, Copyright (c) 2026 ekremx25). Ver THIRD_PARTY.md.
//  Cambios: RyuText y colores matugen de Ryu.
// ============================================================

import QtQuick
import qs.theme
import qs.widgets

DockPopup {
    id: tooltip

    required property string label
    required property real dockScale

    implicitWidth: tooltipText.implicitWidth + 18 * dockScale
    implicitHeight: tooltipText.implicitHeight + 10 * dockScale

    Rectangle {
        anchors.fill: parent
        radius: 9 * tooltip.dockScale
        color: Theme.panelBackground
        border.color: Theme.primary
        border.width: Theme.borderWidth
    }

    RyuText {
        id: tooltipText
        anchors.centerIn: parent
        horizontalAlignment: Text.AlignHCenter
        text: tooltip.label
        color: Theme.surfaceText
        size: 11 * tooltip.dockScale
        weight: Theme.font.medium
    }
}
