// ============================================================
//  Tatsu · Icono del dock
//  Basado en Modules/bar/Dock/DockItem.qml de ekremx25/quickshell
//  (licencia MIT, Copyright (c) 2026 ekremx25). Ver THIRD_PARTY.md.
//  Cambios: colores matugen de Ryu, ventanas de KWin, app minimizada
//  atenuada. Animacion al abrir: bounce | pulse | wiggle | none.
// ============================================================

import QtQuick
import Quickshell
import qs.theme

Item {
    id: itemRoot

    required property var modelData
    required property int index
    required property real dockScale
    required property var panel
    required property var backend
    required property var repeater
    required property var row
    required property var content

    // Celda del icono; en el eje transversal se suma el relleno del dock
    readonly property bool launching: panel.launchingApp !== "" && panel.launchingApp === modelData.appId
    readonly property real cell: (panel.cfgIconSize + 8) * dockScale
    readonly property real cross: cell + panel.cfgPadding * 2 * dockScale
    implicitWidth: panel.isHorizontal ? cell : cross
    implicitHeight: panel.isHorizontal ? cross : cell

    // Ampliacion tipo Mac: crece la celda bajo el mouse y, menos, sus vecinas
    readonly property real mag: {
        if (panel.isDragging || panel.cursorPos < 0) return 1.0;
        var c = itemRoot.mapToItem(itemRoot.content, itemRoot.width / 2, itemRoot.height / 2);
        var p = panel.isHorizontal ? c.x : c.y;
        var dist = Math.abs(panel.cursorPos - p);
        var r = cell * 2.0;
        if (dist >= r) return 1.0;
        return 1.0 + (panel.cfgMagnify - 1.0) * 0.5 * (1 + Math.cos(Math.PI * dist / r));
    }

    Item {
        id: slot
        anchors.centerIn: parent
        width: itemRoot.cell
        height: itemRoot.cell
        scale: itemRoot.mag
        Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }

        // Separador fino entre las fijadas y las abiertas
        Rectangle {
            visible: itemRoot.panel.shouldShowPinnedSeparator(itemRoot.index)
            width: (itemRoot.panel.isHorizontal ? 1 : itemRoot.panel.cfgIconSize * 0.6) * itemRoot.dockScale
            height: (itemRoot.panel.isHorizontal ? itemRoot.panel.cfgIconSize * 0.6 : 1) * itemRoot.dockScale
            color: Theme.alpha(Theme.outline, 0.5)
            x: itemRoot.panel.isHorizontal ? -3 : (parent.width - width) / 2
            y: itemRoot.panel.isHorizontal ? (parent.height - height) / 2 : -3
        }

        Rectangle {
            id: dockItem
            anchors.centerIn: parent
            width: itemRoot.panel.cfgIconSize * itemRoot.dockScale
            height: itemRoot.panel.cfgIconSize * itemRoot.dockScale
            radius: itemRoot.panel.cfgIconSize * 0.25 * itemRoot.dockScale
            color: itemMouse.containsMouse ? Theme.alpha(Theme.primary, 0.18) : "transparent"
            Behavior on color { ColorAnimation { duration: 180 } }

            // Al arrastrar, el hueco de origen se oculta (sigue reservando espacio)
            opacity: itemRoot.panel.isDragging && itemRoot.panel.dragFromIndex === itemRoot.index ? 0.0 : 1.0
            Behavior on opacity { NumberAnimation { duration: 120 } }

            property real hoverScale: 1.0

            readonly property url iconSource: applicationIcon.source

            // Animacion al abrir una app (estilo en cfgLaunchStyle):
            // bounce = salto, pulse = latido, wiggle = balanceo
            property real bounce: 0
            property real pulse: 1
            property real wiggle: 0
            readonly property real bounceHeight: 16 * itemRoot.dockScale
            property int launchCyclesLeft: 0

            // Sigue animando hasta que aparece la ventana (o se agotan los ciclos)
            function launchCycleDone(anim) {
                launchCyclesLeft -= 1;
                if (launchCyclesLeft <= 0) anim.stop();
            }

            SequentialAnimation {
                id: bounceAnim
                loops: Animation.Infinite
                NumberAnimation { target: dockItem; property: "bounce"; to: 1; duration: 230; easing.type: Easing.OutQuad }
                NumberAnimation { target: dockItem; property: "bounce"; to: 0; duration: 230; easing.type: Easing.InQuad }
                ScriptAction { script: dockItem.launchCycleDone(bounceAnim) }
            }

            SequentialAnimation {
                id: pulseAnim
                loops: Animation.Infinite
                NumberAnimation { target: dockItem; property: "pulse"; to: 1.18; duration: 150; easing.type: Easing.OutQuad }
                NumberAnimation { target: dockItem; property: "pulse"; to: 0.94; duration: 150; easing.type: Easing.InOutQuad }
                NumberAnimation { target: dockItem; property: "pulse"; to: 1.0; duration: 160; easing.type: Easing.OutQuad }
                ScriptAction { script: dockItem.launchCycleDone(pulseAnim) }
            }

            SequentialAnimation {
                id: wiggleAnim
                loops: Animation.Infinite
                NumberAnimation { target: dockItem; property: "wiggle"; to: 12; duration: 90; easing.type: Easing.OutSine }
                NumberAnimation { target: dockItem; property: "wiggle"; to: -12; duration: 180; easing.type: Easing.InOutSine }
                NumberAnimation { target: dockItem; property: "wiggle"; to: 6; duration: 120; easing.type: Easing.InOutSine }
                NumberAnimation { target: dockItem; property: "wiggle"; to: 0; duration: 90; easing.type: Easing.OutSine }
                ScriptAction { script: dockItem.launchCycleDone(wiggleAnim) }
            }

            function startBounce() {
                var style = itemRoot.panel.cfgLaunchStyle;
                if (style === "none") return;
                bounceAnim.stop(); pulseAnim.stop(); wiggleAnim.stop();
                bounce = 0; pulse = 1; wiggle = 0;
                launchCyclesLeft = 6;
                if (style === "pulse") pulseAnim.restart();
                else if (style === "wiggle") wiggleAnim.restart();
                else bounceAnim.restart();
            }

            function stopAnim() {
                bounceAnim.stop(); pulseAnim.stop(); wiggleAnim.stop();
                bounce = 0; pulse = 1; wiggle = 0;
            }

            Component.onCompleted: if (itemRoot.launching) startBounce()

            Connections {
                target: itemRoot
                function onLaunchingChanged() {
                    if (itemRoot.launching) dockItem.startBounce();
                    else dockItem.stopAnim();
                }
            }

            transform: [
                Scale {
                    origin.x: dockItem.width / 2
                    origin.y: dockItem.height
                    xScale: dockItem.hoverScale * dockItem.pulse
                    yScale: dockItem.hoverScale * dockItem.pulse
                },
                Rotation {
                    origin.x: dockItem.width / 2
                    origin.y: dockItem.height / 2
                    angle: dockItem.wiggle
                },
                // Salto hacia el lado contrario al borde donde esta el dock
                Translate {
                    readonly property real hop: dockItem.bounce * dockItem.bounceHeight
                    readonly property string edge: itemRoot.panel.cfgPosition
                    x: edge === "left" ? hop : edge === "right" ? -hop : 0
                    y: edge === "top" ? hop : (edge === "left" || edge === "right") ? 0 : -hop
                }
            ]

            Image {
                id: applicationIcon
                anchors.centerIn: parent
                width: (itemRoot.panel.cfgIconSize - 4) * itemRoot.dockScale
                height: width
                opacity: itemRoot.modelData.isMinimized ? 0.45 : 1.0
                Behavior on opacity { NumberAnimation { duration: 180 } }
                source: {
                    if (!itemRoot.modelData.icon) return "image://icon/application-x-executable";
                    if (itemRoot.modelData.icon.startsWith("/")) return "file://" + itemRoot.modelData.icon;
                    return "image://icon/" + itemRoot.backend.resolveThemedIconName(itemRoot.modelData.icon);
                }
                sourceSize: Qt.size(64, 64)
                fillMode: Image.PreserveAspectFit
                smooth: true
                antialiasing: true
                Image {
                    anchors.fill: parent
                    visible: applicationIcon.status === Image.Error
                    source: visible ? "image://icon/application-x-executable" : ""
                    sourceSize: applicationIcon.sourceSize
                    fillMode: Image.PreserveAspectFit
                }
            }

            DockTooltip {
                anchorItem: dockItem
                panel: itemRoot.panel
                dockPosition: itemRoot.panel.cfgPosition
                label: itemRoot.modelData.name
                dockScale: itemRoot.dockScale
                shown: itemRoot.panel.cfgShowLabels && itemMouse.containsMouse
                    && !itemRoot.panel.contextMenuVisible
                    && !itemRoot.panel.isDragging
            }

            MouseArea {
                id: itemMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: itemRoot.panel.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                preventStealing: true

                property real pressX: 0
                property real pressY: 0
                property bool dragStarted: false

                onPressed: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        pressX = mouse.x;
                        pressY = mouse.y;
                        dragStarted = false;
                    }
                }

                onPositionChanged: (mouse) => {
                    if (!pressed) return;

                    if (itemRoot.panel.isDragging) {
                        var pos = mapToItem(itemRoot.panel.contentItem, mouse.x, mouse.y);
                        itemRoot.panel.dragGlobalX = pos.x;
                        itemRoot.panel.dragGlobalY = pos.y;
                    }

                    if (!dragStarted && (Math.abs(mouse.x - pressX) > 4 || Math.abs(mouse.y - pressY) > 4)) {
                        dragStarted = true;
                        itemRoot.panel.isDragging = true;
                        itemRoot.panel.dragFromIndex = itemRoot.index;
                        itemRoot.panel.contextMenuVisible = false;
                        itemRoot.panel.dragIcon = itemRoot.modelData.icon;
                        var startPos = mapToItem(itemRoot.panel.contentItem, mouse.x, mouse.y);
                        itemRoot.panel.dragGlobalX = startPos.x;
                        itemRoot.panel.dragGlobalY = startPos.y;
                    }

                    if (dragStarted) {
                        var pointer = mapToItem(itemRoot.row, mouse.x, mouse.y);
                        var horizontal = itemRoot.panel.isHorizontal;
                        var coordinate = horizontal ? pointer.x : pointer.y;
                        var nearest = -1;
                        var distance = Infinity;
                        for (var i = 0; i < itemRoot.panel.dockItems.length; i++) {
                            var other = itemRoot.repeater.itemAt(i);
                            if (!other) continue;
                            var origin = other.mapToItem(itemRoot.row, 0, 0);
                            var center = horizontal ? origin.x + other.width / 2 : origin.y + other.height / 2;
                            var delta = Math.abs(coordinate - center);
                            if (delta < distance) { distance = delta; nearest = i; }
                        }
                        itemRoot.panel.dragOverIndex = nearest;
                    }
                }

                onReleased: (mouse) => {
                    if (!dragStarted) return;

                    itemRoot.panel.isDragging = false;
                    var globalPos = mapToItem(itemRoot.content, mouse.x, mouse.y);

                    // Soltar fuera del dock (con un pequeno margen) = quitar de las fijadas
                    var isOutside = (globalPos.y < -15
                        || globalPos.y > itemRoot.content.height + 15
                        || globalPos.x < -20
                        || globalPos.x > itemRoot.content.width + 20);
                    var wasPinned = itemRoot.modelData.isPinned;
                    var appIdToDelete = itemRoot.modelData.appId;

                    if (isOutside) {
                        if (wasPinned) itemRoot.backend.unpinApp(appIdToDelete);
                    } else {
                        itemRoot.panel.handleDrop();
                    }

                    itemRoot.panel.dragFromIndex = -1;
                    itemRoot.panel.dragOverIndex = -1;
                    itemRoot.panel.dragIcon = "";
                    dragStarted = false;
                }

                onClicked: (mouse) => {
                    if (dragStarted) return;
                    if (mouse.button === Qt.RightButton) {
                        itemRoot.panel.contextMenuIndex = itemRoot.index;
                        itemRoot.panel.contextMenuVisible = true;
                        return;
                    }

                    itemRoot.panel.contextMenuVisible = false;

                    if (itemRoot.modelData.isRunning && itemRoot.modelData.windowId && itemRoot.modelData.windowId !== -1) {
                        itemRoot.backend.focusWindow(itemRoot.modelData.windowId);
                    } else {
                        itemRoot.backend.launchApp(itemRoot.modelData.cmd);
                        itemRoot.panel.markLaunching(itemRoot.modelData.appId);
                    }
                }
            }
        }

        // Indicador de app abierta (punto o linea), pegado al lado de la celda
        Rectangle {
            id: indicator
            visible: itemRoot.modelData.isRunning
            readonly property bool line: itemRoot.panel.cfgIndicator === "line"
            readonly property bool horiz: itemRoot.panel.isHorizontal
            readonly property real longSide: (line ? itemRoot.panel.cfgIconSize * 0.6 : 5) * itemRoot.dockScale
            readonly property real shortSide: (line ? 2 : 5) * itemRoot.dockScale
            width: horiz ? longSide : shortSide
            height: horiz ? shortSide : longSide
            radius: Math.min(width, height) / 2
            color: Theme.primary
            x: horiz ? (parent.width - width) / 2
                : (itemRoot.panel.cfgPosition === "left" ? 0 : parent.width - width)
            y: horiz ? (itemRoot.panel.cfgPosition === "top" ? 0 : parent.height - height)
                : (parent.height - height) / 2

            Rectangle {
                visible: !indicator.line
                anchors.centerIn: parent
                width: 9 * itemRoot.dockScale
                height: 9 * itemRoot.dockScale
                radius: width / 2
                color: Theme.alpha(Theme.primary, 0.25)
                z: -1
            }
        }

        DockContextMenu {
            anchorItem: dockItem
            panel: itemRoot.panel
            dockPosition: itemRoot.panel.cfgPosition
            modelData: itemRoot.modelData
            dockScale: itemRoot.dockScale
            shown: itemRoot.panel.contextMenuVisible
                && itemRoot.panel.contextMenuIndex === itemRoot.index
            backend: itemRoot.backend
            onCloseRequested: itemRoot.panel.contextMenuVisible = false
        }
    }

    // Marcador de destino al arrastrar
    Rectangle {
        visible: itemRoot.panel.isDragging
            && itemRoot.panel.dragOverIndex === itemRoot.index
            && itemRoot.panel.dragFromIndex !== itemRoot.index

        property bool horizontal: itemRoot.panel.isHorizontal
        property bool afterSource: itemRoot.panel.dragOverIndex > itemRoot.panel.dragFromIndex
        width: horizontal ? 2 * itemRoot.dockScale : itemRoot.width
        height: horizontal ? itemRoot.height : 2 * itemRoot.dockScale
        radius: 1 * itemRoot.dockScale
        color: Theme.primary
        x: horizontal ? (afterSource ? parent.width + 2 : -4) : (parent.width - width) / 2
        y: horizontal ? (parent.height - height) / 2 : (afterSource ? parent.height + 2 : -4)
        z: 50
    }
}
