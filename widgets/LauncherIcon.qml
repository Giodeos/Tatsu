import QtQuick
import QtQuick.Shapes

// ============================================================
//  Tatsu · Ícono del estilo del lanzador
//    "rings" → centro y seis puntos hexagonales
//    "grid"  → cuatro cuadritos
//    "wheel" → un hexágono
//  Lo usan el botón de la barra y el selector del lanzador.
// ============================================================

Item {
    id: root

    property string style: "rings"
    property color color: "white"
    readonly property real u: root.width / 30

    implicitWidth: 30
    implicitHeight: 30

    // Vértices de un hexágono con la punta hacia arriba
    function hexagon(cx, cy, r) {
        const pts = [];
        for (let k = 0; k <= 6; k++) {
            const a = Math.PI / 3 * k + Math.PI / 6;
            pts.push(Qt.point(cx + r * Math.cos(a), cy + r * Math.sin(a)));
        }
        return pts;
    }

    // Anillos: índice 0 = centro, 1 a 6 = alrededor
    Repeater {
        model: root.style === "rings" ? 7 : 0

        Shape {
            id: dot
            required property int index
            readonly property real angle: Math.PI / 3 * (dot.index - 1) - Math.PI / 2
            readonly property real away: dot.index === 0 ? 0 : 11 * root.u

            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: "transparent"
                fillColor: root.color
                PathPolyline {
                    path: root.hexagon(15 * root.u + dot.away * Math.cos(dot.angle),
                                       15 * root.u + dot.away * Math.sin(dot.angle),
                                       (dot.index === 0 ? 5 : 3.8) * root.u)
                }
            }
        }
    }

    // Cuadrícula
    Grid {
        visible: root.style === "grid"
        anchors.centerIn: parent
        columns: 2
        spacing: 4 * root.u

        Repeater {
            model: 4
            Rectangle {
                width: 9 * root.u
                height: width
                radius: 2
                color: "transparent"
                border.color: root.color
                border.width: 1.5
            }
        }
    }

    // Rueda
    Shape {
        visible: root.style === "wheel"
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.color
            strokeWidth: 1.6
            fillColor: "transparent"
            PathPolyline {
                path: root.hexagon(15 * root.u, 15 * root.u, 12 * root.u)
            }
        }
    }
}
