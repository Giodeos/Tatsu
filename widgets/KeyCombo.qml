pragma ComponentBehavior: Bound

import QtQuick
import qs.theme

// Tatsu · Combinación de teclas 3D unidas con +
//   keys = "Super+Shift+Q"   mul = tamaño   lit = resaltada
//   step = teclas pulsadas en la animación del detalle (-1 = sin animación)
Row {
    id: combo

    property string keys: ""
    property real u: 1
    property real mul: 1
    property bool lit: false
    property int step: -1

    spacing: 6 * combo.u * combo.mul

    Repeater {
        model: combo.keys === "" ? [] : combo.keys.split("+")

        delegate: Row {
            id: part
            required property string modelData
            required property int index

            spacing: combo.spacing

            RyuText {
                visible: part.index > 0
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -3 * combo.u * combo.mul
                text: "+"
                size: Math.max(11, Math.round(17 * combo.u * combo.mul))
                weight: 600
                color: Theme.alpha(Theme.clockText, 0.5)
            }

            // Tecla 3D
            Item {
                id: cap

                readonly property real face: 36 * combo.u * combo.mul
                readonly property real depth: 6 * combo.u * combo.mul
                readonly property bool down: combo.step > part.index
                readonly property bool shine: combo.step < 0 ? combo.lit : cap.down

                width: Math.max(cap.face * 1.05, capText.implicitWidth + 26 * combo.u * combo.mul)
                height: cap.face + cap.depth

                // Lado de la tecla (el grosor que se ve abajo); al pulsar se hunde
                Rectangle {
                    y: top.y
                    width: parent.width
                    height: parent.height - top.y
                    radius: 8 * combo.u * combo.mul
                    color: cap.shine ? Qt.darker(Theme.primary, 2.4) : Theme.alpha(Theme.shadow, 0.9)
                }

                // Cara de la tecla
                Rectangle {
                    id: top
                    width: parent.width
                    height: cap.face
                    y: cap.down ? cap.depth * 0.8 : 0
                    Behavior on y { NumberAnimation { duration: 90 } }
                    radius: 8 * combo.u * combo.mul
                    border.width: cap.down ? 2 : 1
                    border.color: Theme.alpha(Theme.clockText, cap.shine ? (cap.down ? 0.95 : 0.5) : 0.25)
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: cap.shine ? Theme.alpha(Theme.primary, 0.85) : Theme.alpha(Theme.clockText, 0.34) }
                        GradientStop { position: 1.0; color: cap.shine ? Theme.alpha(Theme.primary, 0.6) : Theme.alpha(Theme.clockText, 0.20) }
                    }

                    RyuText {
                        id: capText
                        anchors.centerIn: parent
                        text: part.modelData
                        size: Math.max(11, Math.round(17 * combo.u * combo.mul))
                        weight: 700
                        color: Theme.clockText
                    }
                }
            }
        }
    }
}
