pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// ============================================================
//  Tatsu · Explorador de carpetas (árbol)
//  Propio del selector: sin ventanas externas.
//  Teclado: ↑↓ mover · → abrir · ← cerrar · Enter agregar · Esc cancelar
// ============================================================

Item {
    id: root

    property real u: 1
    property bool open: false
    property int cursor: 0

    signal picked(string path)
    signal closed()

    visible: root.open

    readonly property string home: Quickshell.env("HOME")

    function nameOf(path) {
        if (path === root.home) return "Inicio";
        if (path === "/") return "/ (raíz del sistema)";
        if (path.indexOf("/mnt") === 0 || path.indexOf("/run/media") === 0 || path.indexOf("/media") === 0) {
            const parts = path.split("/").filter(x => x !== "");
            return path.split("/").length <= 3 ? path : parts[parts.length - 1];
        }
        return path.split("/").filter(x => x !== "").pop();
    }

    onOpenChanged: {
        if (root.open) {
            model.clear();
            root.cursor = 0;
            starts.running = true;
            keysItem.forceActiveFocus();
        }
    }

    // Puntos de partida: carpeta personal y discos montados
    Process {
        id: starts
        command: ["sh", "-c", "for d in \"$HOME\" /mnt \"/run/media/$USER\" /media /; do [ -d \"$d\" ] && printf '%s\\n' \"$d\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                model.clear();
                text.split("\n").filter(line => line !== "").forEach(path => {
                    model.append({ path: path, label: root.nameOf(path), depth: 0, expanded: false, leaf: false });
                });
            }
        }
    }

    // Subcarpetas de una carpeta
    Process {
        id: lister
        property string parentPath: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let at = -1;
                for (let i = 0; i < model.count; i++) {
                    if (model.get(i).path === lister.parentPath) { at = i; break; }
                }
                if (at < 0) return;
                const depth = model.get(at).depth + 1;
                const names = text.split("\n").filter(line => line !== "").map(line => line.slice(0, -1));
                names.forEach((name, n) => {
                    const path = lister.parentPath === "/" ? "/" + name : lister.parentPath + "/" + name;
                    model.insert(at + 1 + n, { path: path, label: name, depth: depth, expanded: false, leaf: false });
                });
                model.setProperty(at, "expanded", true);
                model.setProperty(at, "leaf", names.length === 0);
            }
        }
    }

    function expand(index) {
        const row = model.get(index);
        if (!row || row.expanded || row.leaf || lister.running) return;
        lister.parentPath = row.path;
        lister.command = ["sh", "-c", "ls -1pL -- \"$1\" 2>/dev/null | grep '/$'", "sh", row.path];
        lister.running = true;
    }

    function collapse(index) {
        const row = model.get(index);
        if (!row || !row.expanded) return;
        let n = 0;
        while (index + 1 + n < model.count && model.get(index + 1 + n).depth > row.depth) n++;
        if (n > 0) model.remove(index + 1, n);
        model.setProperty(index, "expanded", false);
    }

    function confirm() {
        if (root.cursor < 0 || root.cursor >= model.count) return;
        root.picked(model.get(root.cursor).path);
        root.closed();
    }

    ListModel { id: model }

    // Fondo oscuro: un clic fuera cierra el explorador
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.5)

        MouseArea {
            anchors.fill: parent
            onClicked: root.closed()
            onWheel: wheel => wheel.accepted = true
        }
    }

    Item {
        id: keysItem
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) root.closed();
            else if (event.key === Qt.Key_Down) root.cursor = Math.min(model.count - 1, root.cursor + 1);
            else if (event.key === Qt.Key_Up) root.cursor = Math.max(0, root.cursor - 1);
            else if (event.key === Qt.Key_Right) root.expand(root.cursor);
            else if (event.key === Qt.Key_Left) {
                const row = model.get(root.cursor);
                if (row && row.expanded) root.collapse(root.cursor);
                else if (row && row.depth > 0) {
                    for (let i = root.cursor - 1; i >= 0; i--) {
                        if (model.get(i).depth < row.depth) { root.cursor = i; break; }
                    }
                }
            }
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.confirm();
            event.accepted = true;
        }
    }

    Rectangle {
        id: panel
        anchors.centerIn: parent
        width: Math.round(600 * root.u)
        // Crece con las carpetas visibles (entre 5 y 14 filas) y luego usa scroll
        height: Math.round((166 + Math.min(14, Math.max(5, model.count)) * 36) * root.u)

        Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
        radius: Theme.radius.lg
        color: Theme.alpha(Theme.surfaceContainer, 0.97)
        border.width: 1
        border.color: Theme.primary

        // Absorbe los clics dentro del panel
        MouseArea {
            anchors.fill: parent
            onWheel: wheel => wheel.accepted = false
        }

        RyuText {
            id: title
            x: Math.round(24 * root.u)
            y: Math.round(18 * root.u)
            text: "Elegir carpeta de fondos"
            size: Math.round(22 * root.u)
            weight: Theme.font.medium
            color: Theme.surfaceText
        }

        ListView {
            id: list
            anchors.fill: parent
            anchors.topMargin: Math.round(64 * root.u)
            anchors.bottomMargin: Math.round(96 * root.u)
            anchors.leftMargin: Math.round(12 * root.u)
            anchors.rightMargin: Math.round(12 * root.u)
            clip: true
            model: model
            currentIndex: root.cursor
            boundsBehavior: Flickable.StopAtBounds

            onCurrentIndexChanged: list.positionViewAtIndex(list.currentIndex, ListView.Contain)

            delegate: Rectangle {
                id: item

                required property int index
                required property string path
                required property string label
                required property int depth
                required property bool expanded
                required property bool leaf

                width: list.width
                height: Math.round(36 * root.u)
                radius: Theme.radius.sm
                color: item.index === root.cursor ? Theme.alpha(Theme.primary, 0.22)
                    : rowArea.containsMouse ? Theme.alpha(Theme.surfaceContainerHighest, 0.7) : "transparent"

                // Línea guía de cada nivel
                Repeater {
                    model: item.depth
                    Rectangle {
                        required property int index
                        x: Math.round(18 * root.u) + index * Math.round(26 * root.u)
                        width: 1
                        height: item.height
                        color: Theme.alpha(Theme.outline, 0.35)
                    }
                }

                Row {
                    x: Math.round(8 * root.u) + item.depth * Math.round(26 * root.u)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.round(8 * root.u)

                    Text {
                        width: Math.round(20 * root.u)
                        anchors.verticalCenter: parent.verticalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: item.leaf ? "" : item.expanded ? "" : ""
                        font.family: Theme.font.icons
                        font.pixelSize: Math.round(12 * root.u)
                        color: Theme.surfaceVariantText
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font.family: Theme.font.icons
                        font.pixelSize: Math.round(18 * root.u)
                        color: Theme.primary
                    }

                    RyuText {
                        anchors.verticalCenter: parent.verticalCenter
                        text: item.label
                        size: Math.round(17 * root.u)
                        color: Theme.surfaceText
                    }
                }

                MouseArea {
                    id: rowArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.cursor = item.index;
                        if (item.expanded) root.collapse(item.index);
                        else root.expand(item.index);
                    }
                    onDoubleClicked: root.confirm()
                }
            }
        }

        // Carpeta seleccionada
        RyuText {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.round(24 * root.u)
            anchors.rightMargin: Math.round(24 * root.u)
            anchors.bottomMargin: Math.round(66 * root.u)
            elide: Text.ElideMiddle
            text: root.cursor >= 0 && root.cursor < model.count ? model.get(root.cursor).path : ""
            size: Math.round(14 * root.u)
            color: Theme.surfaceVariantText
        }

        RyuText {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.round(24 * root.u)
            anchors.bottomMargin: Math.round(26 * root.u)
            text: "↑↓ mover · → abrir · ← cerrar · doble clic o Enter: agregar"
            size: Math.round(13 * root.u)
            color: Theme.surfaceVariantText
            opacity: 0.85
        }

        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: Math.round(20 * root.u)
            anchors.bottomMargin: Math.round(16 * root.u)
            spacing: Math.round(10 * root.u)

            Rectangle {
                width: Math.round(96 * root.u)
                height: Math.round(36 * root.u)
                radius: Theme.radius.sm
                color: cancel.containsMouse ? Theme.surfaceContainerHighest : "transparent"
                border.width: 1
                border.color: Theme.alpha(Theme.outline, 0.5)

                RyuText {
                    anchors.centerIn: parent
                    text: "Cancelar"
                    size: Math.round(15 * root.u)
                    color: Theme.surfaceText
                }

                MouseArea {
                    id: cancel
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closed()
                }
            }

            Rectangle {
                width: Math.round(96 * root.u)
                height: Math.round(36 * root.u)
                radius: Theme.radius.sm
                color: add.containsMouse ? Qt.lighter(Theme.primary, 1.12) : Theme.primary

                RyuText {
                    anchors.centerIn: parent
                    text: "Agregar"
                    size: Math.round(15 * root.u)
                    weight: Theme.font.medium
                    color: Theme.primaryText
                }

                MouseArea {
                    id: add
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.confirm()
                }
            }
        }
    }
}
