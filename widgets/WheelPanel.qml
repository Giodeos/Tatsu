import QtQuick
import QtQuick.Shapes
import qs.theme
import qs.widgets

// Hexágono grande que sale de la rueda y muestra los controles de una
// sección (Ryu 4.20k). El padre le da radio, centro y giro; lo que se
// ponga dentro de este elemento va al área de contenido.
Item {
    id: panel

    property real r: 0               // radio (del centro a una punta)
    property real cx: 0              // centro X
    property real cy: 0              // centro Y
    property real rot: 0             // grados (30 = lado plano hacia arriba)
    property real contentOpacity: 0  // 0 = solo el hexágono, 1 = con controles
    property string title: ""
    property var icon: 0

    default property alias content: body.data

        width: r * 2
        height: r * 2
        x: cx - r
        y: cy - r
        visible: r > 2

        // --- Fondo: el hexágono gira, el contenido no ---
        Item {
            anchors.fill: parent
            rotation: panel.rot

            Shape {
                id: hexShape
                width: panel.r * Math.sqrt(3)
                height: panel.r * 2
                anchors.centerIn: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    fillColor: Theme.alpha(Theme.panelBackground, 0.9)
                    strokeColor: Theme.alpha(Theme.primary, 0.9)
                    strokeWidth: 2.5
                    joinStyle: ShapePath.RoundJoin

                    PathPolyline {
                        path: [
                            Qt.point(hexShape.width / 2, 0),
                            Qt.point(hexShape.width, panel.r / 2),
                            Qt.point(hexShape.width, panel.r * 1.5),
                            Qt.point(hexShape.width / 2, panel.r * 2),
                            Qt.point(0, panel.r * 1.5),
                            Qt.point(0, panel.r / 2),
                            Qt.point(hexShape.width / 2, 0)
                        ]
                    }
                }
            }
        }

        // --- Contenido (nunca gira) ---
        Item {
            id: area
            anchors.centerIn: parent
            width: panel.r * 1.5
            height: panel.r * 1.35
            opacity: panel.contentOpacity

            Row {
                id: head
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: panel.r * 0.05

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: typeof panel.icon === "number" ? String.fromCodePoint(panel.icon) : panel.icon
                    font.family: Theme.font.icons
                    font.pixelSize: panel.r * 0.13
                    color: Theme.primary
                }
                RyuText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: panel.title
                    size: Math.round(panel.r * 0.1)
                    color: Theme.surfaceText
                }
            }

            Item {
                id: body
                anchors.top: head.bottom
                anchors.topMargin: panel.r * 0.06
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
            }
        }
}
