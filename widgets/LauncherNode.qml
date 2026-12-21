pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Hexágono del lanzador (app, carpeta o rama)
// ============================================================

Item {
    id: root

    property var item
    property real size: 100
    property bool current: false
    property bool compact: false
    // Solo ícono si es muy pequeño; el nombre aparece al señalarlo.
    // Las acciones comparten ícono: siempre llevan nombre.
    readonly property bool named: !root.compact || root.current
        || (root.item !== undefined && root.item.type === "action")
    property color accent: Theme.primary
    property bool hearts: item !== undefined && item.type === "app"
    readonly property alias iconImage: icon

    signal pointed(point at)       // at: posición del mouse en la pantalla
    signal clicked()
    signal wheeled(int direction)

    width: root.size
    height: root.size
    z: root.current ? 2 : 1

    Item {
        id: body
        anchors.fill: parent
        scale: root.current ? 1.14 : 1
        Behavior on scale { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: root.current ? root.accent : Theme.alpha(Theme.primary, 0.65)
                strokeWidth: root.current ? 2.5 : 1.2
                fillColor: root.current ? Qt.tint(Theme.surfaceContainer, Theme.alpha(root.accent, 0.22))
                                        : Theme.surfaceContainer

                PathPolyline {
                    path: {
                        const c = root.size / 2;
                        const r = c - 2;
                        const points = [];
                        for (let k = 0; k <= 6; k++) {
                            const a = Math.PI / 3 * k + Math.PI / 6;
                            points.push(Qt.point(c + r * Math.cos(a), c + r * Math.sin(a)));
                        }
                        return points;
                    }
                }
            }
        }

        // Ícono y nombre dentro del hexágono: las líneas no los cruzan
        Image {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            // Ícono y nombre se centran juntos en el hexágono
            y: Math.round((root.size - height - (label.visible ? root.size * 0.04 + label.contentHeight : 0)) / 2 - root.size * 0.03)
            width: Math.round(root.size * (root.named ? 0.34 : 0.48))
            height: width
            sourceSize: Qt.size(128, 128)
            source: root.item ? (String(root.item.icon).startsWith("/") ? "file://" + root.item.icon
                    : Quickshell.iconPath(root.item.icon, "application-x-executable")) : ""
        }

        // Franja ancha del hexágono; la letra se achica si no cabe
        RyuText {
            id: label
            visible: root.named
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(icon.y + icon.height + root.size * 0.04)
            width: Math.round(root.size * 0.66)
            height: Math.round(root.size * 0.25)
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            fontSizeMode: Text.Fit
            minimumPixelSize: 8
            elide: Text.ElideRight
            lineHeight: 0.9
            text: root.item ? root.item.name : ""
            size: Math.max(9, Math.round(root.size * 0.11))
            color: root.current ? Theme.clockText : Theme.alpha(Theme.clockText, 0.78)
        }
    }

    MouseArea {
        id: hoverArea
        property point at
        anchors.fill: parent
        hoverEnabled: true
        onEntered: { hoverArea.at = hoverArea.mapToItem(null, hoverArea.mouseX, hoverArea.mouseY); delay.restart(); }
        onPositionChanged: event => {
            hoverArea.at = hoverArea.mapToItem(null, event.x, event.y);
            if (!delay.running) delay.restart();
        }
        onExited: delay.stop()
        onClicked: root.clicked()
        onWheel: wheel => root.wheeled(wheel.angleDelta.y < 0 ? 1 : -1)
    }

    // Pausa corta: pasar de largo no cambia la rama abierta
    Timer {
        id: delay
        interval: 110
        onTriggered: root.pointed(hoverArea.at)
    }

    // ---------- Corazón ----------
    Text {
        id: heart
        readonly property bool full: root.hearts && Launcher.isFavorite(root.item.id)

        visible: root.hearts && root.current
        x: root.width - width * 0.8
        y: -height * 0.15
        text: String.fromCodePoint(heart.full ? 0xF02D1 : 0xF02D5)
        font.family: Theme.font.icons
        font.pixelSize: Math.max(13, Math.round(root.size * 0.22))
        color: heart.full ? root.accent : Theme.clockText

        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            onClicked: Launcher.toggleFavorite(root.item.id)
        }
    }
}
