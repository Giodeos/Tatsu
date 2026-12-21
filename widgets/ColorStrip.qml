pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.theme
import qs.services

// Tatsu · Franja de color del filtro (selector de fondos)

Item {
    id: strip

    property real u: 1
    property color swatch: "gray"
    property string label: ""
    property int count: 0
    property bool picked: false
    property bool dimmed: false
    property bool focused: false
    readonly property real slant: Math.round(11 * strip.u)
    readonly property bool hot: stripArea.containsMouse

    signal clicked()

    width: Math.round(30 * strip.u)
    height: Math.round(38 * strip.u)
    opacity: strip.dimmed && !strip.hot && !strip.focused ? 0.38 : 1
    z: strip.picked || strip.focused || strip.hot ? 2 : 0

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: strip.picked || strip.focused ? Theme.primaryText : Theme.alpha(Theme.outline, 0.5)
            strokeWidth: strip.picked || strip.focused ? 3 : 1
            fillColor: strip.swatch
            startX: strip.slant
            startY: 0
            PathLine { x: strip.width; y: 0 }
            PathLine { x: strip.width - strip.slant; y: strip.height }
            PathLine { x: 0; y: strip.height }
            PathLine { x: strip.slant; y: 0 }
        }
    }

    Rectangle {
        visible: strip.hot || strip.focused
        z: 20
        anchors.horizontalCenter: parent.horizontalCenter
        y: strip.height + Math.round(6 * strip.u)
        width: stripTip.width + Math.round(16 * strip.u)
        height: stripTip.height + Math.round(11 * strip.u)
        radius: Theme.radius.sm
        color: Theme.alpha(Theme.surfaceContainerHighest, 0.96)
        border.width: 1
        border.color: Theme.alpha(Theme.outline, 0.4)

        RyuText {
            id: stripTip
            anchors.centerIn: parent
            text: Wallpapers.coloring ? "Analizando colores…"
                : strip.label + (strip.count > 0 ? "  " + strip.count : "")
            size: Math.round(13 * strip.u)
            color: Theme.surfaceText
        }
    }

    MouseArea {
        id: stripArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: strip.clicked()
    }
}
