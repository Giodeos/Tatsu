// ============================================================
//  Ryu Shell · Dock
//  Basado en Modules/bar/Dock/Dock.qml de ekremx25/quickshell
//  (licencia MIT, Copyright (c) 2026 ekremx25). Ver THIRD_PARTY.md.
//  Cambios: ventanas desde KWin (Overview), ajustes de Ryu,
//  sin liquid glass, poof ni modulos. Un solo DockBackend.
// ============================================================

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.theme
import qs.services

Scope {
    id: dockRoot

    DockBackend {
        id: dockBackend
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: dockWindow
            required property var modelData
            screen: modelData

            // ── Ajustes (con valores por defecto hasta tener la seccion en el panel 4.20) ──
            function opt(key, def) {
                var names = { showDock: "show", dockPosition: "position", dockAlignment: "alignment", indicatorStyle: "indicator", dockPadding: "padding", bottomMargin: "margin", dockPoof: "poof" };
                var c = Theme.dockSettings;
                var k = names[key] !== undefined ? names[key] : key;
                return (c && c[k] !== undefined) ? c[k] : def;
            }

            property bool cfgShow: opt("showDock", true)
            property string cfgPosition: opt("dockPosition", "left")
            property string cfgAlignmentRaw: opt("dockAlignment", "center")
            property string cfgAlignment: {
                var a = cfgAlignmentRaw === "left" ? "start" : (cfgAlignmentRaw === "right" ? "end" : cfgAlignmentRaw);
                if (isHorizontal) return "start";
                if (cfgPosition === "right" && a === "center") return "start";
                return a;
            }
            property string cfgLaunchStyle: opt("launchStyle", "wiggle")
            property bool cfgPoof: opt("dockPoof", true)
            property string cfgIndicator: opt("indicatorStyle", "line")
            property real cfgIconSize: opt("iconSize", 40)
            property real cfgItemSpacing: opt("itemSpacing", 6)
            property real cfgPadding: opt("dockPadding", 8)
            property real cfgMargin: opt("bottomMargin", 0)
            property bool cfgShowBackground: opt("showBackground", true)
            property bool cfgShowBorder: opt("showBorder", true)
            property bool cfgAutoHide: opt("autoHide", true)
            property bool cfgHideInGaming: opt("hideInGaming", true)
            property bool cfgShowLabels: opt("showLabels", false)
            property bool cfgReserveSpace: opt("reserveSpace", false)
            property bool cfgLiquidGlass: opt("liquidGlass", false) && cfgShowBackground
            property bool cfgSettingsButton: opt("settingsButton", true)
            property real cfgMagnify: opt("magnify", 145) / 100
            property real cursorPos: dockHover.hovered ? (isHorizontal ? dockHover.point.position.x : dockHover.point.position.y) : -1
            property bool cfgGlassShimmer: opt("glassShimmer", true)
            property bool cfgGlassDroplet: opt("glassDroplet", false)
            property real cfgDropletSize: opt("dropletSize", 20)

            readonly property bool isHorizontal: cfgPosition === "bottom" || cfgPosition === "top"
            readonly property bool hiddenByGaming: cfgHideInGaming && GamingMode.active

            // Escala: pantallas grandes (TV 4K) usan 1.5 si no se fija otra
            property bool is4K: modelData.height > 1800
            property real dockScale: opt("dockScale", 1.0)

            visible: shownLatch
            // La ventana solo aparece o desaparece con la rueda cerrada (evita robar el foco y que KWin cancele Mostrar escritorio)
            readonly property bool wantVisible: cfgShow && !hiddenByGaming
            property bool shownLatch: cfgShow && !hiddenByGaming
            onShownLatchChanged: console.log("DOCK ventana", shownLatch, Date.now())
            onWantVisibleChanged: { if (!Wheel.blockDock) shownLatch = wantVisible; }
            Connections {
                target: Wheel
                function onBlockDockChanged() { if (!Wheel.blockDock) dockWindow.shownLatch = dockWindow.wantVisible; }
            }

            // Estado que viene del backend
            property var dockItems: dockBackend.dockItems

            property int contextMenuIndex: -1
            property bool contextMenuVisible: false
            property int dragFromIndex: -1
            property int dragOverIndex: -1
            property bool isDragging: false
            property real dragGlobalX: 0
            property real dragGlobalY: 0
            property string dragIcon: ""
            property bool dockContainsMouse: dockHover.hovered || tabHover.hovered

            anchors {
                bottom: cfgPosition === "bottom"
                top: cfgPosition === "top"
                left: cfgPosition === "left"
                right: cfgPosition === "right"
            }

            // Autohide: se esconde solo si el raton no esta encima
            // Arriba y abajo el dock siempre se oculta (solo queda la pestana)
            property bool autoHideEff: cfgAutoHide || isHorizontal
            // Se esconde 0,7 s despues de que el raton sale; al volver se muestra al instante
            property bool wantHide: Wheel.blockDock || autoHideEff && !dockContainsMouse && !contextMenuVisible && !isDragging
            property bool shouldHide: autoHideEff && !dockContainsMouse && !contextMenuVisible && !isDragging
            onWantHideChanged: {
                if (wantHide) { if (Wheel.blockDock) shouldHide = true; else hideTimer.restart(); }
                else { hideTimer.stop(); shouldHide = false; }
            }
            Timer {
                id: hideTimer
                interval: 700
                onTriggered: dockWindow.shouldHide = dockWindow.wantHide
            }
            property real dockThickness: isHorizontal ? dockContent.implicitHeight : dockContent.implicitWidth
            // Deja 2 px en el borde para poder volver a mostrarlo
            property real hideOffset: edgeInset * dockScale
            // Separacion del dock respecto a la barra/marco: la misma de las ventanas
            readonly property real innerOff: Math.max(edgePad, (windowGap + cfgMargin) * dockScale)
            // Centro de la pestana (arriba/abajo): bajo el icono del lanzador
            readonly property real tabCenter: launcherPos ? launcherPos.x : dockContent.x + 32
            // Al ocultarse, el dock se desliza fuera de su ventana (queda invisible)
            property real hideShift: shouldHide ? (dockThickness + innerOff + 4) : 0
            Behavior on hideShift { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

            margins {
                bottom: cfgPosition === "bottom" ? hideOffset : 0
                top: cfgPosition === "top" ? hideOffset : 0
                left: cfgPosition === "left" ? hideOffset : 0
                right: cfgPosition === "right" ? hideOffset : 0
            }

            color: "transparent"
            mask: Region {
                x: dockWindow.shouldHide ? tabZone.x : dockContent.x
                y: dockWindow.shouldHide ? tabZone.y : dockContent.y
                width: dockWindow.shouldHide ? tabZone.width : dockContent.width
                height: dockWindow.shouldHide ? tabZone.height : dockContent.height
            }

            // Espacio transparente para el rebote al abrir una app
            readonly property real bounceRoom: 22 * dockScale
            readonly property real edgePad: 3

            // Posicion de esta ventana en la pantalla (para el cristal)
            readonly property real windowScreenX: {
                if (isHorizontal) return cfgAlignment === "center" ? (screen.width - implicitWidth) / 2 : 0;
                return cfgPosition === "left" ? hideOffset : screen.width - hideOffset - implicitWidth;
            }
            readonly property real windowScreenY: {
                if (!isHorizontal) return cfgAlignment === "center" ? (screen.height - implicitHeight) / 2 : 0;
                return cfgPosition === "top" ? hideOffset : screen.height - hideOffset - implicitHeight;
            }

            // Distancia del borde igual a la de las ventanas (la reserva que hace la barra)
            readonly property bool barOnThisEdge: Theme.barPosition === cfgPosition && !BarPanels.barHidden
            readonly property bool floatingBar: Theme.barDesign === "nagare" || Theme.barDesign === "shima" || Theme.barDesign === "tama"
            // Espacio que reserva la barra en un borde (donde empiezan las ventanas)
            function insetFor(edge) {
                if (GamingMode.active) return 0;
                // Area real de las ventanas segun KWin (salvo el borde que reserva el propio dock)
                var ar = dockBackend.areas[screen.name];
                var own = edge === cfgPosition && cfgReserveSpace && !autoHideEff;
                if (ar && !own) {
                    if (edge === "left") return ar.x;
                    if (edge === "top") return ar.y;
                    if (edge === "right") return screen.width - ar.x - ar.w;
                    return screen.height - ar.y - ar.h;
                }
                const onEdge = Theme.barPosition === edge && !BarPanels.barHidden;
                if (floatingBar) return onEdge ? Theme.size.barGap + Theme.size.barHeight : 0;
                return onEdge ? Theme.size.barHeight : Theme.size.frame;
            }
            readonly property var launcherPos: BarPanels.launchers[screen.name] ?? null
            // Separacion de las ventanas respecto al area de KWin (medida: 10 px)
            property int windowGap: 10
            readonly property real edgeInset: insetFor(cfgPosition)
            implicitWidth: isHorizontal ? (cfgAlignment === "center" ? dockContent.implicitWidth + edgePad * 2 : screen.width) : (dockThickness + bounceRoom + innerOff)
            implicitHeight: isHorizontal ? (dockThickness + bounceRoom + innerOff) : screen.height

            exclusiveZone: (cfgReserveSpace && !autoHideEff) ? dockThickness + (edgeInset + cfgMargin) * dockScale : -1

            WlrLayershell.namespace: "ryu-dock-apps"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.keyboardFocus: contextMenuVisible ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

            DockGhostIcon {
                isDragging: dockWindow.isDragging
                dragIcon: dockWindow.dragIcon
                dragGlobalX: dockWindow.dragGlobalX
                dragGlobalY: dockWindow.dragGlobalY
                dockScale: dockWindow.dockScale
                backend: dockBackend
            }

            function shouldShowPinnedSeparator(itemIndex) {
                if (itemIndex === 0 || itemIndex >= dockItems.length) return false;
                var prev = dockItems[itemIndex - 1];
                var curr = dockItems[itemIndex];
                return !!(prev && curr && prev.isPinned && !curr.isPinned);
            }

            // Soltar un icono: reordenar fijadas o fijar una app abierta
            function handleDrop() {
                var fromIndex = dragFromIndex;
                var toIndex = dragOverIndex;
                if (fromIndex < 0 || fromIndex >= dockItems.length) return;
                if (toIndex < 0) toIndex = 0;
                if (toIndex >= dockItems.length) toIndex = dockItems.length - 1;
                if (fromIndex === toIndex) return;

                var pinnedCount = 0;
                for (var i = 0; i < dockItems.length; i++) {
                    if (dockItems[i].isPinned) pinnedCount++;
                }
                var fromItem = dockItems[fromIndex];
                var toItem = dockItems[toIndex];

                if (fromItem.isPinned) {
                    var toPinned = (toItem && toItem.isPinned) ? toIndex : pinnedCount - 1;
                    dockBackend.reorderPinned(fromIndex, toPinned);
                } else {
                    var insertIdx = (toItem && toItem.isPinned) ? toIndex : pinnedCount;
                    dockBackend.pinAppAt(fromItem.appId, insertIdx);
                }
            }

            // App que se esta abriendo (la animacion vive aqui para sobrevivir a la reconstruccion)
            property string launchingApp: ""
            function markLaunching(appId) {
                launchingApp = appId;
                launchTimer.restart();
            }
            Timer {
                id: launchTimer
                interval: 1400
                onTriggered: dockWindow.launchingApp = ""
            }

            // Poof estilo macOS centrado en (x, y) de la ventana
            Component { id: poofComponent; DockPoof {} }
            function spawnPoof(x, y, iconSource) {
                if (!cfgPoof) return;
                var size = cfgIconSize * dockScale;
                var item = poofComponent.createObject(dockWindow.contentItem, { iconSource: iconSource, iconSize: size, z: 100 });
                if (!item) return;
                item.x = x - item.width / 2;
                item.y = y - item.height / 2;
            }

            // Escape cierra el menu contextual
            Item {
                anchors.fill: parent
                z: -2
                focus: true
                Keys.onEscapePressed: dockWindow.contextMenuVisible = false
            }

            // Clic fuera del dock: cierra el menu contextual
            MouseArea {
                anchors.fill: parent
                z: -1
                hoverEnabled: true
                onClicked: dockWindow.contextMenuVisible = false
            }

            // Pestana del dock oculto: pastilla fina que recuerda que esta ahi; al pasar el mouse sale el dock
            Item {
                id: tabZone
                readonly property real longSide: 64 * dockWindow.dockScale
                readonly property real shortSide: 14 * dockWindow.dockScale
                width: dockWindow.isHorizontal ? longSide : shortSide
                height: dockWindow.isHorizontal ? shortSide : longSide
                // Arriba/abajo: justo bajo (o sobre) el icono del lanzador
                x: {
                    if (!dockWindow.isHorizontal) return dockWindow.cfgPosition === "left" ? 0 : parent.width - width;
                    return Math.round(Math.max(0, Math.min(parent.width - width, dockWindow.tabCenter - width / 2)));
                }
                y: dockWindow.isHorizontal ? (dockWindow.cfgPosition === "top" ? 0 : parent.height - height) : Math.round(dockContent.y + (dockContent.height - height) / 2)

                HoverHandler { id: tabHover }

                Rectangle {
                    width: dockWindow.isHorizontal ? 40 * dockWindow.dockScale : 4 * dockWindow.dockScale
                    height: dockWindow.isHorizontal ? 4 * dockWindow.dockScale : 40 * dockWindow.dockScale
                    radius: 2 * dockWindow.dockScale
                    color: Theme.primary
                    opacity: (dockWindow.shouldHide && !Wheel.blockDock) ? 0.8 : 0
                    Behavior on opacity { NumberAnimation { duration: 220 } }
                    x: dockWindow.isHorizontal ? Math.round(dockWindow.tabCenter - tabZone.x - width / 2) : (dockWindow.cfgPosition === "left" ? 0 : parent.width - width)
                    y: dockWindow.isHorizontal ? (dockWindow.cfgPosition === "top" ? 0 : parent.height - height) : (parent.height - height) / 2
                }
            }

            Rectangle {
                id: dockContent

                x: {
                    if (dockWindow.isHorizontal) {
                        if (dockWindow.cfgAlignment === "start") return Math.round(dockWindow.windowGap + dockWindow.insetFor("left"));
                        if (dockWindow.cfgAlignment === "end") return Math.round(parent.width - width - dockWindow.windowGap + dockWindow.insetFor("right"));
                        return Math.round((parent.width - width) / 2);
                    }
                    return Math.round(dockWindow.cfgPosition === "right" ? parent.width - width - dockWindow.innerOff : dockWindow.innerOff);
                }
                y: {
                    if (!dockWindow.isHorizontal) {
                        if (dockWindow.cfgAlignment === "start") return Math.round(dockWindow.windowGap + dockWindow.insetFor("top"));
                        if (dockWindow.cfgAlignment === "end") return Math.round(parent.height - height - dockWindow.windowGap + dockWindow.insetFor("bottom"));
                        var top = dockWindow.windowGap + dockWindow.insetFor("top");
                        var bottom = dockWindow.windowGap + dockWindow.insetFor("bottom");
                        return Math.round(top + (parent.height - top - bottom - height) / 2);
                    }
                    if (dockWindow.cfgPosition === "top") return Math.round(dockWindow.innerOff);
                    return Math.round(parent.height - height - dockWindow.innerOff);
                }
                Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutQuad } }

                // Animacion de entrada
                opacity: 0
                scale: 0.82
                property real entryOffset: 60
                transform: Translate {
                    x: dockWindow.isHorizontal ? 0 : (dockWindow.cfgPosition === "left" ? -(dockContent.entryOffset + dockWindow.hideShift) : (dockContent.entryOffset + dockWindow.hideShift))
                    y: dockWindow.isHorizontal ? (dockWindow.cfgPosition === "top" ? -(dockContent.entryOffset + dockWindow.hideShift) : (dockContent.entryOffset + dockWindow.hideShift)) : 0
                }
                Component.onCompleted: Qt.callLater(function() { dockEnterAnim.start() })
                ParallelAnimation {
                    id: dockEnterAnim
                    NumberAnimation { target: dockContent; property: "opacity"; from: 0; to: 1; duration: 600; easing.type: Easing.OutCubic }
                    NumberAnimation { target: dockContent; property: "scale"; from: 0.82; to: 1; duration: 540; easing.type: Easing.OutBack }
                    NumberAnimation { target: dockContent; property: "entryOffset"; to: 0; duration: 540; easing.type: Easing.OutBack }
                }

                implicitWidth: Math.ceil(dockRow.implicitWidth + (dockWindow.isHorizontal ? dockWindow.cfgPadding * 2 : 8) * dockWindow.dockScale)
                implicitHeight: Math.ceil(dockRow.implicitHeight + (dockWindow.isHorizontal ? 0 : dockWindow.cfgPadding * 2) * dockWindow.dockScale)
                radius: 14 * dockWindow.dockScale
                color: "transparent"

                // Cristal liquido (opcional): reemplaza al fondo plano
                Loader {
                    anchors.fill: parent
                    anchors.margins: 1
                    z: -1
                    active: dockWindow.cfgLiquidGlass
                    sourceComponent: LiquidGlass {
                        screen: dockWindow.screen
                        screenX: dockWindow.windowScreenX + dockContent.x + 1
                        screenY: dockWindow.windowScreenY + dockContent.y + 1
                        radius: dockContent.radius - 1
                        tint: Theme.primary
                        hovered: dockHover.hovered && dockWindow.cfgGlassDroplet
                        pointerX: dockHover.point.position.x
                        pointerY: dockHover.point.position.y
                        pointerRadius: dockWindow.cfgDropletSize
                        shimmerEnabled: dockWindow.cfgGlassShimmer
                    }
                }

                // Fondo del dock, 1 px hacia adentro para que no asome detras del marco
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: parent.radius - 1
                    antialiasing: true
                    visible: dockWindow.cfgShowBackground && !dockWindow.cfgLiquidGlass
                    color: Theme.panelBackground
                }

                // Marco del dock, aparte del fondo para que el borde salga limpio
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    antialiasing: true
                    visible: dockWindow.cfgShowBackground && dockWindow.cfgShowBorder
                    border.color: Theme.primary
                    border.width: Math.max(2, Theme.borderWidth)
                    z: 10
                }

                // Detecta el raton sobre el dock y sus hijos sin quitarles los clics
                HoverHandler {
                    id: dockHover
                }

                Grid {
                    id: dockRow
                    columns: dockWindow.isHorizontal ? Math.max(1, dockWindow.dockItems.length + (dockWindow.cfgSettingsButton ? 1 : 0)) : 1
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter
                    anchors.centerIn: parent
                    spacing: dockWindow.cfgItemSpacing * dockWindow.dockScale

                    Repeater {
                        id: dockRepeater
                        model: dockWindow.dockItems

                        DockItem {
                            dockScale: dockWindow.dockScale
                            panel: dockWindow
                            backend: dockBackend
                            repeater: dockRepeater
                            row: dockRow
                            content: dockContent
                        }
                    }

                    DockSettingsButton {
                        visible: dockWindow.cfgSettingsButton
                        panel: dockWindow
                        dockScale: dockWindow.dockScale
                    }
                }
            }
        }
    }
}
