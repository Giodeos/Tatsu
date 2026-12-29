import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.SystemTray
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Bandeja del sistema (cajón plegable)
//  En reposo solo se ve la flecha; al pasar el mouse se
//  despliegan las apps (colores originales) hacia el lado
//  contrario a los indicadores. Se recoge ≈350 ms después de
//  sacar el mouse (o al cerrar el menú de una app).
//  Separada de Pulso por un espacio extra pequeño (gap).
//  Sin recorte: las apps escondidas quedan invisibles y
//  desactivadas (no reciben clics).
//
//  Aviso de pendientes (color de error de matugen):
//    - cajón cerrado → punto con latido suave en la flecha
//    - cajón abierto → punto fijo en la app que avisa
//    Cuenta como pendiente: estado estándar NeedsAttention, o
//    un ícono que diga "updates-available" (arch-update /
//    Cachy-Update solo cambia su ícono).
//
//    clic izquierdo → abre la app (o su menú si solo tiene menú)
//    clic derecho   → menú de la app
//    clic central   → acción secundaria
//    rueda          → desplazamiento (si la app lo usa)
//
//  Se oculta sola si no hay apps en la bandeja.
// ============================================================

Item {
    id: root

    property bool vertical: false
    property bool collapsed: false          // menú de pestañas abierto (Ryūketsu)

    readonly property int box: Theme.size.systemIcon + 4
    readonly property int appIcon: Theme.size.systemIcon - 5
    readonly property int arrow: 16         // caja angosta de la flecha
    readonly property int gap: 4            // espacio extra hacia Pulso

    property bool open: false
    property int menusOpen: 0
    // Abierta con el teclado (solo en el monitor del mouse)
    readonly property bool keyOpen: BarPanels.trayScreen !== ""
        && BarPanels.trayScreen === (root.QsWindow.window?.screen?.name ?? "")
    readonly property bool expanded: root.open || root.keyOpen || root.menusOpen > 0
    onExpandedChanged: if (root.expanded) PanelLog.note("Bandeja")   // vigía (5.7)

    // ¿La app tiene algo pendiente?
    function isPending(item) {
        if (!item) return false;
        if (item.status === Status.NeedsAttention) return true;
        const icon = String(item.icon);
        return icon.indexOf("updates-available") >= 0;
    }

    // Apps visibles (KDE oculta las "pasivas")
    readonly property int count: {
        const list = SystemTray.items.values;
        let n = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].status !== Status.Passive) n++;
        }
        return n;
    }

    // Alguna app visible con pendiente
    readonly property bool pending: {
        const list = SystemTray.items.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].status !== Status.Passive && root.isPending(list[i])) return true;
        }
        return false;
    }

    visible: root.count > 0

    // Largo visible del cajón (sin el gap)
    readonly property real shown: root.expanded
        ? (root.vertical ? content.height : content.width)
        : root.arrow

    width: root.vertical ? root.box : root.shown + root.gap
    height: root.vertical ? root.shown + root.gap : root.box

    Behavior on width {
        NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
    }
    Behavior on height {
        NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
    }

    opacity: root.collapsed ? 0 : 1
    enabled: !root.collapsed
    Behavior on opacity {
        NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
    }

    // ---------- Abrir / recoger ----------
    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered) {
                closeTimer.stop();
                root.open = true;
            } else {
                closeTimer.restart();
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 350
        onTriggered: {
            if (!hover.hovered && root.menusOpen === 0) root.open = false;
        }
    }

    // ---------- Contenido: apps + flecha ----------
    // Posición calculada (sin anclajes): la flecha queda siempre
    // pegada al gap, del lado de Pulso, y las apps salen hacia afuera.
    Grid {
        id: content

        columns: root.vertical ? 1 : 100
        spacing: Theme.spacing.sm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        x: root.vertical ? (root.width - content.width) / 2
                         : root.width - root.gap - content.width
        y: root.vertical ? root.height - root.gap - content.height
                         : (root.height - content.height) / 2

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: app

                required property SystemTrayItem modelData

                width: root.box
                height: root.box
                visible: app.modelData.status !== Status.Passive
                enabled: root.expanded

                opacity: root.expanded ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
                }

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: root.appIcon
                    source: app.modelData.icon
                    scale: appMouse.pressed ? 0.88 : (appMouse.containsMouse ? 1.1 : 1.0)

                    Behavior on scale {
                        NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
                    }
                }

                // Punto de aviso fijo en la app (cajón abierto)
                Rectangle {
                    visible: root.isPending(app.modelData)
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.error
                    anchors.top: parent.top
                    anchors.right: parent.right
                }

                QsMenuAnchor {
                    id: appMenu
                    menu: app.modelData.menu
                    anchor.item: app
                    anchor.edges: root.vertical ? Edges.Left : Edges.Bottom
                    anchor.gravity: root.vertical ? Edges.Left : Edges.Bottom

                    onVisibleChanged: {
                        if (visible) {
                            root.menusOpen++;
                        } else {
                            root.menusOpen = Math.max(0, root.menusOpen - 1);
                            if (!hover.hovered) closeTimer.restart();
                        }
                    }
                }

                MouseArea {
                    id: appMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton) {
                            app.modelData.secondaryActivate();
                        } else if (mouse.button === Qt.RightButton || app.modelData.onlyMenu) {
                            if (app.modelData.hasMenu) appMenu.open();
                        } else {
                            if ((app.modelData.id + app.modelData.title + app.modelData.icon).toLowerCase().includes("steam")) Quickshell.execDetached(["steam", "steam://open/main"]); else app.modelData.activate();
                        }
                    }
                    onWheel: wheel => {
                        if (wheel.angleDelta.y !== 0)
                            app.modelData.scroll(wheel.angleDelta.y, false);
                    }
                }
            }
        }

        // Flecha del cajón (siempre visible, junto a Pulso)
        Item {
            id: arrowBox
            width: root.vertical ? root.box : root.arrow
            height: root.vertical ? root.arrow : root.box

            Text {
                anchors.centerIn: parent
                text: String.fromCodePoint(root.vertical ? 0xF0143 : 0xF0141)
                font.family: Theme.font.icons
                font.pixelSize: Theme.size.systemIcon
                color: Theme.primary
                rotation: root.expanded ? 180 : 0

                Behavior on rotation {
                    NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
                }
            }

            // ---------- Aviso de pendientes (cajón cerrado) ----------
            Item {
                id: alert

                readonly property bool on: root.pending && !root.expanded

                width: 6
                height: 6
                x: root.vertical ? parent.width - width - 4 : -1
                y: root.vertical ? -height / 4 : 3

                opacity: alert.on ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
                }

                // Halo que late
                Rectangle {
                    id: halo
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    radius: width / 2
                    color: Theme.error
                    opacity: 0
                }

                // Punto
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Theme.error
                }

                SequentialAnimation {
                    running: alert.on
                    loops: 3   // late 3 veces; luego queda el punto fijo (5.7)

                    ParallelAnimation {
                        NumberAnimation {
                            target: halo; property: "scale"
                            from: 1; to: 2.6
                            duration: 1100; easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: halo; property: "opacity"
                            from: 0.6; to: 0
                            duration: 1100; easing.type: Easing.OutCubic
                        }
                    }
                    PauseAnimation { duration: 1900 }
                }
            }
        }
    }
}