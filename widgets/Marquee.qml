import QtQuick
import qs.theme

// ============================================================
//  Tatsu · Texto que se desliza si no cabe
//  · Solo se mueve si active es true, el texto es más largo
//    que el espacio y es visible
//  · Pausa, se desliza hasta el final, pausa y vuelve
//  Uso:  Marquee { width: 200; text: "…"; active: panelAbierto }
// ============================================================

Item {
    id: mq

    property string text: ""
    property bool active: true
    property color color: Theme.surfaceText
    property string fontFamily: Theme.font.ui
    property int fontSize: 13
    readonly property real overflow: Math.max(0, mqText.implicitWidth - width)

    clip: true
    height: mqText.implicitHeight

    Text {
        id: mqText
        x: 0
        text: mq.text
        color: mq.color
        font.family: mq.fontFamily
        font.pixelSize: mq.fontSize
    }

    SequentialAnimation {
        running: mq.active && mq.visible && mq.overflow > 0
        loops: Animation.Infinite
        onRunningChanged: if (!running) mqText.x = 0

        PauseAnimation { duration: 2500 }
        NumberAnimation {
            target: mqText
            property: "x"
            from: 0
            to: -mq.overflow
            duration: Math.max(1200, mq.overflow * 35)
            easing.type: Easing.InOutSine
        }
        PauseAnimation { duration: 1500 }
        NumberAnimation {
            target: mqText
            property: "x"
            to: 0
            duration: 500
            easing.type: Easing.OutCubic
        }
    }
}
