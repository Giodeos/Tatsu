import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import qs.theme
import qs.widgets
import qs.services

// Un hexágono de la rueda de ajustes (Ryu 4.20k)
// Punta hacia arriba. El padre le da el radio `r` ya escalado
// y el centro (cx, cy) en coordenadas de la ventana.
//
// Rendimiento: todo se dibuja UNA vez a un tamaño fijo (`rBase`, el mayor
// que puede tener) y el giro solo cambia la escala (`r / rBase`). Así la
// forma, la sombra y los textos no se recalculan en cada fotograma.
Item {
    id: hex

    property real r: 60            // radio actual (del centro a una punta)
    property real rBase: r         // radio al que se dibuja (el mayor posible)
    property real cx: 0            // centro X
    property real cy: 0            // centro Y
    property int icon: 0           // código del ícono (Theme.font.icons)
    property string label: ""
    property bool showLabel: true
    property int labelSide: 1      // 1 = etiqueta a la derecha, -1 = a la izquierda
    property bool selected: false  // hexágono central de la rueda
    property bool hovered: mouse.containsMouse

    signal activated()

    width: rBase * Math.sqrt(3)
    height: rBase * 2
    x: cx - width / 2
    y: cy - height / 2
    scale: rBase > 0 ? r / rBase : 1

    // --- Sombra con la forma del hexágono (más grande y difuminada) ---
    Item {
        id: shadowSrc
        visible: false
        width: hex.width * 1.04
        height: hex.height * 1.04
        anchors.centerIn: parent

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Qt.rgba(0, 0, 0, 0.4)
                strokeColor: "transparent"

                PathPolyline {
                    path: [
                        Qt.point(shadowSrc.width / 2, 0),
                        Qt.point(shadowSrc.width, shadowSrc.height / 4),
                        Qt.point(shadowSrc.width, shadowSrc.height * 0.75),
                        Qt.point(shadowSrc.width / 2, shadowSrc.height),
                        Qt.point(0, shadowSrc.height * 0.75),
                        Qt.point(0, shadowSrc.height / 4),
                        Qt.point(shadowSrc.width / 2, 0)
                    ]
                }
            }
        }
    }
    MultiEffect {
        source: shadowSrc
        anchors.fill: shadowSrc
        blurEnabled: true
        blur: 1.0
        blurMax: Math.max(4, Math.round(hex.rBase * 0.06))
    }

    // --- El hexágono ---
    // Se vuelve a crear si cambia el tamaño base (otra pantalla): la forma ya
    // dibujada no se actualizaba y el borde quedaba más grande o más pequeño.
    onRBaseChanged: {
        shapeLoader.active = false;
        shapeLoader.active = true;
    }

    Loader {
        id: shapeLoader
        anchors.fill: parent
        sourceComponent: Component {
        Shape {
                preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: Theme.alpha(Theme.primary, hex.selected ? 0.45 : (hex.hovered ? 0.36 : 0.28))
                strokeColor: Theme.alpha(Wheel.bgLight ? Qt.darker(Theme.primary, 1.8) : Theme.primary, hex.selected ? 1.0 : 0.6)
                strokeWidth: hex.selected ? 2.5 : 1.5
                joinStyle: ShapePath.RoundJoin

                PathPolyline {
                    path: [
                        Qt.point(hex.width / 2, 0),
                        Qt.point(hex.width, hex.rBase / 2),
                        Qt.point(hex.width, hex.rBase * 1.5),
                        Qt.point(hex.width / 2, hex.rBase * 2),
                        Qt.point(0, hex.rBase * 1.5),
                        Qt.point(0, hex.rBase / 2),
                        Qt.point(hex.width / 2, 0)
                    ]
                }
            }
        }
        }
    }

    Text {
        anchors.centerIn: parent
        text: String.fromCodePoint(hex.icon)
        font.family: Theme.font.icons
        font.pixelSize: hex.rBase * 0.7
        color: Wheel.bgLight ? Qt.darker(Theme.primary, 2.2) : Theme.primary
    }

    // --- Etiqueta con sombra suave ---
    Item {
        id: labelBox
        visible: hex.showLabel
        width: labelText.width
        height: labelText.height
        x: hex.labelSide > 0 ? hex.width + 10 : -width - 10
        anchors.verticalCenter: parent.verticalCenter

        layer.enabled: hex.showLabel
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Wheel.bgLight ? "white" : "black"
            shadowOpacity: 1.0
            shadowBlur: 1.0
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0
        }

        RyuText {
            id: labelText
            text: hex.label
            size: Math.max(11, hex.rBase * 0.24)
            color: Wheel.bgLight ? Qt.rgba(0.07, 0.08, 0.1, 1) : Theme.surfaceText
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        onClicked: hex.activated()
    }
}
