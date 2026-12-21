// ============================================================
//  Tatsu · Menu del clic derecho del dock
//  Basado en Modules/bar/Dock/DockContextMenu.qml de ekremx25/quickshell
//  (licencia MIT, Copyright (c) 2026 ekremx25). Ver THIRD_PARTY.md.
//  Cambios: textos en espanol con RyuText, colores de Ryu, sin poof.
//  El acceso a los ajustes del dock se agrega con la seccion del panel 4.20.
// ============================================================

import QtQuick
import qs.theme
import qs.widgets

DockPopup {
    id: menu

    required property var modelData
    required property real dockScale
    required property var backend

    signal closeRequested()

    // Poof solo cuando el icono realmente sale del dock
    function poofAnchor() {
        if (!menu.panel || !menu.anchorItem) return;
        var c = menu.anchorItem.mapToItem(null, menu.anchorItem.width / 2, menu.anchorItem.height / 2);
        menu.panel.spawnPoof(c.x, c.y, menu.anchorItem.iconSource);
    }

    implicitWidth: menuContent.implicitWidth + 16 * dockScale
    implicitHeight: menuContent.implicitHeight + 12 * dockScale

    Rectangle {
        anchors.fill: parent
        radius: 12 * menu.dockScale
        color: Theme.panelBackground
        border.color: Theme.primary
        border.width: Theme.borderWidth

        HoverHandler { id: menuHover }
    }

    // Si el mouse deja el dock y el menu, se cierra solo
    Timer {
        interval: 1500
        running: menu.shown && !menuHover.hovered && !menu.panel.dockContainsMouse
        onTriggered: menu.closeRequested()
    }

    component MenuAction: Rectangle {
        required property string label
        required property color labelColor
        required property var activate

        width: 150 * menu.dockScale
        height: 30 * menu.dockScale
        radius: 8 * menu.dockScale
        color: actionMouse.containsMouse ? Theme.alpha(Theme.primary, 0.18) : "transparent"

        RyuText {
            anchors.centerIn: parent
            text: parent.label
            color: parent.labelColor
            size: 12 * menu.dockScale
            weight: Theme.font.medium
        }

        MouseArea {
            id: actionMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: if (parent.activate) parent.activate()
        }
    }

    Column {
        id: menuContent
        anchors.centerIn: parent
        spacing: 2

        MenuAction {
            label: menu.modelData.isPinned ? "Quitar del dock" : "Fijar en el dock"
            labelColor: menu.modelData.isPinned ? Theme.error : Theme.primary
            activate: function() {
                if (menu.modelData.isPinned) {
                    if (!menu.modelData.isRunning) menu.poofAnchor();
                    menu.backend.unpinApp(menu.modelData.appId);
                } else
                    menu.backend.pinApp(menu.modelData.appId);
                menu.closeRequested();
            }
        }

        MenuAction {
            visible: menu.modelData.isRunning
            label: "Cerrar aplicacion"
            labelColor: Theme.surfaceText
            activate: function() {
                if (menu.modelData.isRunning && menu.modelData.windowId) {
                    if (!menu.modelData.isPinned) menu.poofAnchor();
                    menu.backend.closeWindow(menu.modelData.windowId);
                }
                menu.closeRequested();
            }
        }
    }
}
