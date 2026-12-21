pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.theme

// ============================================================
//  Tatsu · Un nivel de la constelación: líneas + hexágonos
//  Las posiciones las calcula la ventana. Aquí solo se dibuja:
//  cada hijo tiene su propia línea desde la estrella de su padre
//  (recta o curva para rodear); llega a una punta o a la mitad de
//  un lado, y todo se anima.
// ============================================================

Item {
    id: root

    property var items: []          // elementos de este nivel
    property var points: []         // posición de cada uno
    property var ctrls: []          // curva de la línea de cada uno (punto de control)
    property real size: 100
    property bool compact: false    // muy pequeños: solo el ícono
    property point center
    property Item lineLayer         // capa común, debajo de todos los hexágonos
    // Primer nivel: la línea sale del círculo central
    property bool fromCenter: false
    property real inner: 0
    // Ramas: de dónde salen y por qué estrella pasan
    property point origin
    property real originSize: 0
    property point hub

    property int current: -1
    property color accent: Theme.primary
    readonly property var currentNode: root.current >= 0 && root.current < nodes.count
        ? nodes.itemAt(root.current) : null
    readonly property point currentSpot: root.currentNode ? root.currentNode.spot : root.center

    signal pointed(int index, point at)
    signal clicked(int index)
    signal wheeled(int direction)

    Behavior on size { NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }

    property point hubShown: root.hub
    Behavior on hubShown { PropertyAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }

    readonly property real zoom: 1.14       // crecimiento del señalado

    // Punto del borde del hexágono (cada 30°: lado o punta) que mira hacia «to»
    function anchor(middle, size, scale, to) {
        const k = Math.round(Math.atan2(to.y - middle.y, to.x - middle.x) / (Math.PI / 6));
        const a = k * Math.PI / 6;
        const r = (size / 2 - 2) * scale;
        const d = k % 2 === 0 ? r * Math.cos(Math.PI / 6) : r;
        return Qt.point(middle.x + d * Math.cos(a), middle.y + d * Math.sin(a));
    }

    // Tronco (del elemento padre a la estrella) y la estrella
    Item {
        parent: root.lineLayer
        anchors.fill: parent
        visible: !root.fromCenter && root.items.length > 0

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                id: trunk
                readonly property point from: root.anchor(root.origin, root.originSize, root.zoom, root.hubShown)
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                strokeColor: root.accent
                strokeWidth: 2
                startX: trunk.from.x
                startY: trunk.from.y
                PathLine { x: root.hubShown.x; y: root.hubShown.y }
            }
        }

        Rectangle {
            width: 7
            height: 7
            radius: 3.5
            antialiasing: true
            color: root.accent
            x: root.hubShown.x - 3.5
            y: root.hubShown.y - 3.5
        }
    }

    Repeater {
        id: nodes
        model: root.items.length

        LauncherNode {
            id: node
            required property int index
            property point spot: root.points[node.index] ?? root.hubShown
            Behavior on spot { PropertyAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }
            // Curva de su línea (si va recta, el control queda en medio)
            property point ctrl: root.ctrls[node.index] ?? node.spot
            Behavior on ctrl { PropertyAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }

            item: root.items[node.index]
            size: root.size
            compact: root.compact
            current: root.current === node.index
            accent: root.accent
            x: node.spot.x - width / 2
            y: node.spot.y - height / 2
            onPointed: at => root.pointed(node.index, at)
            onClicked: root.clicked(node.index)
            onWheeled: direction => root.wheeled(direction)

            NumberAnimation on opacity { from: 0; to: 1; duration: Theme.anim.normal }

            // Su línea va en la capa de abajo y sigue al hexágono
            Shape {
                id: link
                readonly property real a: Math.atan2(node.spot.y - root.center.y, node.spot.x - root.center.x)
                readonly property point start: root.fromCenter
                    ? Qt.point(root.center.x + root.inner * Math.cos(link.a), root.center.y + root.inner * Math.sin(link.a))
                    : root.hubShown
                // entra al hexágono por el lado que mira hacia la curva
                readonly property point end: root.anchor(node.spot, root.size, node.current ? root.zoom : 1,
                                                         root.fromCenter ? link.start : node.ctrl)

                parent: root.lineLayer
                anchors.fill: parent
                visible: node.visible && (!root.fromCenter || node.current)
                opacity: node.opacity
                z: node.current ? 1 : 0
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    strokeColor: Theme.alpha(root.accent, node.current ? 1 : 0.4)
                    strokeWidth: node.current ? 2 : 1.2
                    startX: link.start.x
                    startY: link.start.y
                    PathQuad {
                        x: link.end.x
                        y: link.end.y
                        controlX: root.fromCenter ? (link.start.x + link.end.x) / 2 : node.ctrl.x
                        controlY: root.fromCenter ? (link.start.y + link.end.y) / 2 : node.ctrl.y
                    }
                }
            }
        }
    }
}
