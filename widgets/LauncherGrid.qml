pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Lanzador · Cuadrícula
//  4×4 fijo, fichas «escama», apps y carpetas juntas, sin marco.
//  Escribir busca. Flechas mueven; la rueda del mouse baja o sube
//  filas; la línea fina del costado muestra dónde estás.
// ============================================================

Item {
    id: root

    property real u: 1
    property string query: ""
    property int current: 0
    property int rowOffset: 0

    readonly property int cols: 4
    readonly property int rows: 4
    readonly property real tile: 168 * root.u
    readonly property real gap: 22 * root.u
    readonly property var items: root.query.trim() !== "" ? Launcher.search(root.query, 400) : Launcher.gridItems
    readonly property int totalRows: Math.ceil(root.items.length / root.cols)
    readonly property int maxOffset: Math.max(0, root.totalRows - root.rows)

    function reset() {
        root.query = "";
        root.current = 0;
        root.rowOffset = 0;
    }

    // Señala un elemento y corre las filas para que se vea
    function move(to) {
        if (root.items.length === 0) return;
        root.current = Math.max(0, Math.min(root.items.length - 1, to));
        const row = Math.floor(root.current / root.cols);
        if (row < root.rowOffset) root.rowOffset = row;
        if (row >= root.rowOffset + root.rows) root.rowOffset = row - root.rows + 1;
    }

    // Rueda del mouse: baja o sube una fila; lo señalado sigue a la vista
    function scroll(step) {
        root.rowOffset = Math.max(0, Math.min(root.maxOffset, root.rowOffset + step));
        const first = root.rowOffset * root.cols;
        const last = Math.min(root.items.length - 1, first + root.rows * root.cols - 1);
        if (root.current < first) root.current = first;
        if (root.current > last) root.current = last;
    }

    function handleKey(event) {
        const key = event.key;
        if (key === Qt.Key_Escape) {
            if (root.query !== "") root.reset();
            else Launcher.close();
        } else if (key === Qt.Key_Right) root.move(root.current + 1);
        else if (key === Qt.Key_Left) root.move(root.current - 1);
        else if (key === Qt.Key_Down) root.move(root.current + root.cols);
        else if (key === Qt.Key_Up) root.move(root.current - root.cols);
        else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            if (root.items[root.current]) Launcher.activate(root.items[root.current]);
        } else if (key === Qt.Key_Backspace) {
            root.query = root.query.slice(0, -1);
            root.current = 0;
            root.rowOffset = 0;
        } else if (event.text.length === 1 && event.text >= " " && (root.query !== "" || event.text !== " ")
                   && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            root.query += event.text;
            root.current = 0;
            root.rowOffset = 0;
        }
    }

    // ---------- Cuadrícula ----------
    Item {
        id: board
        width: root.cols * root.tile + (root.cols - 1) * root.gap
        height: root.rows * root.tile + (root.rows - 1) * root.gap
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 30 * root.u

        Repeater {
            model: root.rows * root.cols

            Item {
                id: slot
                required property int index
                readonly property int at: root.rowOffset * root.cols + slot.index
                readonly property var item: root.items[slot.at]
                readonly property bool current: root.current === slot.at

                visible: slot.item !== undefined
                width: root.tile
                height: root.tile
                x: (slot.index % root.cols) * (root.tile + root.gap)
                y: Math.floor(slot.index / root.cols) * (root.tile + root.gap)

                Item {
                    anchors.fill: parent
                    scale: slot.current ? 1.06 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }

                    // Escama: esquinas cortadas arriba-izquierda y abajo-derecha
                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: slot.current ? Theme.primary : Theme.alpha(Theme.primary, 0.45)
                            strokeWidth: slot.current ? 2.5 : 1.2
                            fillColor: slot.current ? Qt.tint(Theme.surfaceContainer, Theme.alpha(Theme.primary, 0.22))
                                                    : Theme.alpha(Theme.surfaceContainer, 0.92)
                            PathPolyline {
                                path: {
                                    const w = root.tile, c = w * 0.22;
                                    return [Qt.point(c, 1), Qt.point(w - 1, 1), Qt.point(w - 1, w - c),
                                            Qt.point(w - c, w - 1), Qt.point(1, w - 1), Qt.point(1, c), Qt.point(c, 1)];
                                }
                            }
                        }
                    }

                    Image {
                        id: icon
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: root.tile * 0.17
                        width: root.tile * 0.4
                        height: width
                        sourceSize: Qt.size(128, 128)
                        source: slot.item ? (String(slot.item.icon).startsWith("/") ? "file://" + slot.item.icon
                                : Quickshell.iconPath(slot.item.icon, "application-x-executable")) : ""
                    }

                    RyuText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: icon.y + icon.height + root.tile * 0.06
                        width: root.tile * 0.8
                        height: root.tile * 0.24
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        fontSizeMode: Text.Fit
                        minimumPixelSize: 9
                        elide: Text.ElideRight
                        lineHeight: 0.9
                        text: slot.item ? slot.item.name : ""
                        size: Math.max(11, Math.round(root.tile * 0.1))
                        color: slot.current ? Theme.clockText : Theme.alpha(Theme.clockText, 0.8)
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: root.current = slot.at
                    onClicked: Launcher.activate(slot.item)
                    onWheel: wheel => root.scroll(wheel.angleDelta.y < 0 ? 1 : -1)
                }

                // Corazón (solo apps): fija o quita de favoritas
                Text {
                    id: heart
                    readonly property bool full: slot.item !== undefined && slot.item.type === "app" && Launcher.isFavorite(slot.item.id)
                    visible: slot.current && slot.item !== undefined && slot.item.type === "app"
                    x: root.tile - width - root.tile * 0.06
                    y: root.tile * 0.05
                    text: String.fromCodePoint(heart.full ? 0xF02D1 : 0xF02D5)
                    font.family: Theme.font.icons
                    font.pixelSize: Math.max(13, Math.round(root.tile * 0.15))
                    color: heart.full ? Theme.primary : Theme.clockText

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        onClicked: Launcher.toggleFavorite(slot.item.id)
                    }
                }
            }
        }

        RyuText {
            visible: root.items.length === 0
            anchors.centerIn: parent
            text: "Sin resultados"
            size: Math.max(13, Math.round(24 * root.u))
            color: Theme.alpha(Theme.clockText, 0.8)
        }
    }

    // ---------- Línea fina de posición ----------
    Item {
        visible: root.totalRows > root.rows
        x: board.x + board.width + 34 * root.u
        y: board.y
        width: 3 * root.u
        height: board.height

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Theme.alpha(Theme.clockText, 0.12)
        }

        Rectangle {
            width: parent.width
            radius: width / 2
            color: Theme.alpha(Theme.primary, 0.85)
            height: parent.height * root.rows / Math.max(root.rows, root.totalRows)
            y: parent.height * root.rowOffset / Math.max(1, root.totalRows)
            Behavior on y { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }
        }
    }

    // ---------- Buscador casi invisible ----------
    Rectangle {
        anchors.horizontalCenter: board.horizontalCenter
        y: board.y - height - 34 * root.u
        width: board.width * 0.6
        height: 52 * root.u
        radius: height / 2
        color: Theme.alpha(Theme.shadow, root.query !== "" ? 0.24 : 0.12)
        Behavior on color { ColorAnimation { duration: Theme.anim.fast } }

        RyuText {
            anchors.verticalCenter: parent.verticalCenter
            x: parent.height * 0.5
            width: parent.width - parent.height
            elide: Text.ElideLeft
            text: "→   " + (root.query !== "" ? root.query : "Buscar")
            size: Math.max(13, Math.round(22 * root.u))
            color: Theme.alpha(Theme.clockText, root.query !== "" ? 0.85 : 0.35)
        }
    }
}
