import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Botón del lanzador en la barra
//  Va antes de los escritorios. Su ícono cambia según el
//  estilo activo del lanzador.
//  Clic = abrir / cerrar el lanzador.
// ============================================================

Item {
    id: root

    readonly property bool vertical: Theme.barPosition === "left" || Theme.barPosition === "right"
    readonly property int box: Theme.size.systemIcon + 4
    readonly property int extraGap: 8        // separación extra con los escritorios

    width: root.box + (root.vertical ? 0 : root.extraGap)
    height: root.box + (root.vertical ? root.extraGap : 0)

    LauncherIcon {
        x: 1
        y: 1
        width: root.box - 2
        height: width
        style: Launcher.style
        color: Theme.primary
        scale: area.pressed ? 0.88 : (area.containsMouse ? 1.1 : 1.0)

        Behavior on scale {
            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
        }
    }

    // Posicion en pantalla del centro del boton (para la pestana del dock, 4.18)
    function publishPos() {
        const w = root.QsWindow.window;
        if (!w || !w.screen) return;
        const p = root.mapToItem(null, root.box / 2, root.box / 2);
        const a = w.anchors, m = w.margins;
        const sw = w.screen.width, sh = w.screen.height;
        const wx = (a && a.left) ? (m ? m.left : 0) : ((a && a.right) ? sw - w.width - (m ? m.right : 0) : (sw - w.width) / 2);
        const wy = (a && a.top) ? (m ? m.top : 0) : ((a && a.bottom) ? sh - w.height - (m ? m.bottom : 0) : (sh - w.height) / 2);
        BarPanels.setLauncher(w.screen.name, Math.round(wx + p.x), Math.round(wy + p.y));
    }
    Timer { id: posTimer; interval: 150; onTriggered: root.publishPos() }
    onXChanged: posTimer.restart()
    onYChanged: posTimer.restart()
    Component.onCompleted: posTimer.restart()
    Connections {
        target: root.parent
        function onXChanged() { posTimer.restart(); }
        function onYChanged() { posTimer.restart(); }
    }
    Connections {
        target: root.QsWindow.window
        function onWidthChanged() { posTimer.restart(); }
        function onHeightChanged() { posTimer.restart(); }
    }

    MouseArea {
        id: area
        width: root.box
        height: root.box
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Launcher.toggle()
    }
}
