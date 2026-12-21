pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import qs.services

// Tatsu · Lista desplegable con filtro del gestor de atajos
//  Enter o ↓ la abre, escribir filtra, ↑ ↓ recorren,
//  Enter elige, Esc la cierra.
Item {
    id: root

    property real u: 1
    property string hint: ""
    property var options: []            // [{ kind, arg, label }]
    property var current: null          // opción elegida
    property bool open: false
    property int at: 0                  // opción resaltada
    property alias input: input
    signal chosen(var option)

    height: 50 * root.u

    readonly property var found: {
        const words = Keybinds.norm(input.text).split(/\s+/).filter(w => w !== "");
        return root.options.filter(a => words.every(w => Keybinds.norm(a.label + " " + a.arg).indexOf(w) >= 0));
    }

    function same(a, b) {
        return a !== null && b !== null && a.kind === b.kind && a.arg === b.arg;
    }

    function show() {
        root.open = true;
        root.at = Math.max(0, root.found.findIndex(a => root.same(a, root.current)));
        Qt.callLater(root.follow);
    }

    function reset() {
        root.open = false;
        input.text = "";
    }

    function move(dir) {
        root.at = Math.max(0, Math.min(root.found.length - 1, root.at + dir));
        root.follow();
    }

    function follow() {
        if (root.open) view.positionViewAtIndex(root.at, ListView.Contain);
    }

    function pick(option) {
        root.reset();
        root.chosen(option);
    }

    Rectangle {
        anchors.fill: parent
        radius: 14 * root.u
        color: Theme.alpha(Theme.shadow, 0.22)
        border.width: input.activeFocus ? 3 : 1
        border.color: input.activeFocus ? Theme.clockText : Theme.alpha(Theme.clockText, 0.12)

        RyuText {
            id: shown
            visible: input.text === ""
            x: 18 * root.u
            width: parent.width - 70 * root.u
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
            text: root.current ? root.current.label : root.hint
            size: Math.max(11, Math.round(19 * root.u))
            color: Theme.alpha(Theme.clockText, root.current ? 0.95 : 0.4)
        }

        RyuText {
            anchors.right: parent.right
            anchors.rightMargin: 18 * root.u
            anchors.verticalCenter: parent.verticalCenter
            text: root.open ? "▴" : "▾"
            size: Math.max(11, Math.round(20 * root.u))
            color: Theme.primary
        }

        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: 18 * root.u
            anchors.rightMargin: 52 * root.u
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: Theme.clockText
            selectionColor: Theme.alpha(Theme.primary, 0.5)
            font.family: shown.font.family
            font.pixelSize: shown.font.pixelSize
            onTextEdited: {
                root.open = true;
                root.at = 0;
                root.follow();
            }
            onActiveFocusChanged: if (!activeFocus) root.reset()

            Keys.onPressed: event => {
                const key = event.key;
                if (key === Qt.Key_Down || key === Qt.Key_Up) {
                    if (!root.open) root.show();
                    else root.move(key === Qt.Key_Down ? 1 : -1);
                } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
                    if (!event.isAutoRepeat) {
                        if (!root.open) root.show();
                        else if (root.found[root.at]) root.pick(root.found[root.at]);
                    }
                } else if (key === Qt.Key_Escape && root.open) {
                    root.reset();
                } else return;                  // Tab y lo demás siguen su camino
                event.accepted = true;
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: {
                input.forceActiveFocus();
                if (root.open) root.reset();
                else root.show();
            }
        }
    }

    // ---------- Lista desplegada ----------
    Rectangle {
        visible: root.open
        y: root.height + 6 * root.u
        width: parent.width
        height: Math.max(1, Math.min(6, root.found.length)) * 44 * root.u + 12 * root.u
        radius: 14 * root.u
        color: Theme.background
        border.width: 1
        border.color: Theme.alpha(Theme.primary, 0.6)

        // Que la rueda no mueva lo que hay detrás
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onWheel: wheel => wheel.accepted = true
        }

        RyuText {
            visible: root.found.length === 0
            anchors.centerIn: parent
            text: "Sin resultados"
            size: Math.max(11, Math.round(18 * root.u))
            color: Theme.alpha(Theme.clockText, 0.5)
        }

        ListView {
            id: view
            anchors.fill: parent
            anchors.margins: 6 * root.u
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.found

            delegate: Rectangle {
                id: item
                required property var modelData
                required property int index

                width: ListView.view.width
                height: 44 * root.u
                radius: 10 * root.u
                color: item.index === root.at ? Theme.alpha(Theme.primary, 0.3)
                : root.same(item.modelData, root.current) ? Theme.alpha(Theme.primary, 0.12) : "transparent"

                RyuText {
                    x: 12 * root.u
                    width: parent.width - 24 * root.u
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: item.modelData.label + (item.modelData.kind === "app" || item.modelData.label === item.modelData.arg
                    ? "" : "   ·   " + item.modelData.arg)
                    size: Math.max(11, Math.round(18 * root.u))
                    color: Theme.clockText
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: root.at = item.index
                    onClicked: root.pick(item.modelData)
                }
            }
        }
    }
}
