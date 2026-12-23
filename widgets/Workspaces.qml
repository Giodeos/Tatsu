import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Escritorios de la barra
//  Cada barra muestra los escritorios de SU pantalla.
//  · Una sola pantalla: 1–5 siempre; 6–10 solo con ventanas.
//  · Varias pantallas: el rango de settings.json
//    (workspaces.screenRanges), p. ej. KTC 1–5 y TV 6–10.
//    Cada barra muestra solo los suyos (KWinDesktops.ranges).
//  Con una sola se muestran también el escritorio actual y los
//  que tienen ventanas.
//  Clic = ir a ese escritorio · rueda = anterior / siguiente.
// ============================================================

Item {
    id: root

    property string screenName: ""
    property bool vertical: false

    readonly property int currentNum: KWinDesktops.current(root.screenName)
    readonly property var occupiedList: KWinDesktops.occupied(root.screenName)

    readonly property var visibleList: {
        const total = KWinDesktops.total;
        const range = KWinDesktops.ranges[root.screenName];
        const base = range ? range : [1, Theme.wsAlwaysVisible];

        const set = {};
        for (let n = base[0]; n <= Math.min(base[1], total); n++)
            set[n] = true;
        set[root.currentNum] = true;
        for (let i = 0; i < root.occupiedList.length; i++)
            set[root.occupiedList[i]] = true;

        return Object.keys(set).map(Number)
            .filter(n => range ? n >= range[0] && n <= range[1] : n >= 1 && n <= total)
            .sort((a, b) => a - b);
    }

    // Dibujos del motivo Ryu (los colores se ponen al usarlos)
    property string headTemplate: ""
    property string flameTemplate: ""
    property string skullTemplate: ""

    FileView {
        path: Quickshell.shellDir + "/assets/workspaces/ryu-dragon-head.svg"
        printErrors: false
        onLoaded: root.headTemplate = text()
    }
    FileView {
        path: Quickshell.shellDir + "/assets/workspaces/ryu-flame.svg"
        printErrors: false
        onLoaded: root.flameTemplate = text()
    }
    FileView {
        path: Quickshell.shellDir + "/assets/workspaces/ryu-skull.svg"
        printErrors: false
        onLoaded: root.skullTemplate = text()
    }

    implicitWidth: strip.implicitWidth
    implicitHeight: strip.implicitHeight

    Grid {
        id: strip
        anchors.centerIn: parent
        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: Theme.spacing.sm
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        Repeater {
            model: root.visibleList

            WorkspaceIcon {
                required property int modelData
                number: modelData
                role: modelData === root.currentNum ? "active"
                    : (modelData < root.currentNum ? "before" : "after")
                occupied: root.occupiedList.indexOf(modelData) !== -1
                headTemplate: root.headTemplate
                flameTemplate: root.flameTemplate
                skullTemplate: root.skullTemplate
            }
        }
    }

    // Rueda del mouse: anterior / siguiente de los visibles
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const list = root.visibleList;
            const i = list.indexOf(root.currentNum);
            const next = event.angleDelta.y < 0 ? i + 1 : i - 1;
            if (next >= 0 && next < list.length)
                KWinDesktops.activate(list[next]);
        }
    }
}