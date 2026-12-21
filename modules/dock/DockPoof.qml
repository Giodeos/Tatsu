// ============================================================
//  Tatsu · Poof del dock
//  Basado en Modules/bar/Dock/DockPoof.qml de ekremx25/quickshell
//  (licencia MIT, Copyright (c) 2026 ekremx25). Ver THIRD_PARTY.md.
//  Cambios: colores de Ryu, duraciones fijas.
// ============================================================

import QtQuick
import qs.theme

// Estilo macOS: el icono se encoge y un anillo de humo se expande y se desvanece.
// Se destruye solo al terminar.
Item {
    id: poof

    property url iconSource
    property real iconSize: 32
    signal finished()

    width: iconSize * 2.6
    height: iconSize * 2.6

    Image {
        id: ghost
        anchors.centerIn: parent
        width: poof.iconSize
        height: poof.iconSize
        source: poof.iconSource
        sourceSize: Qt.size(64, 64)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    Repeater {
        id: puffs
        model: 7
        Rectangle {
            required property int index
            readonly property real angle: index / 7 * Math.PI * 2 + 0.4
            readonly property real reach: poof.iconSize * (0.55 + (index % 3) * 0.12)
            property real t: 0

            width: poof.iconSize * (0.42 + (index % 2) * 0.12)
            height: width
            radius: width / 2
            x: poof.width / 2 - width / 2 + Math.cos(angle) * reach * t
            y: poof.height / 2 - height / 2 + Math.sin(angle) * reach * t - poof.iconSize * 0.25 * t
            scale: 0.3 + 1.1 * t
            opacity: (1 - t) * 0.85
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha("#ffffff", 0.95) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.surfaceText, 0.55) }
            }

            NumberAnimation on t {
                from: 0; to: 1
                duration: 520 + (index % 3) * 60
                easing.type: Easing.OutCubic
            }
        }
    }

    ParallelAnimation {
        running: true
        NumberAnimation { target: ghost; property: "scale"; from: 1; to: 0.15; duration: 260; easing.type: Easing.InBack }
        NumberAnimation { target: ghost; property: "opacity"; from: 1; to: 0; duration: 260; easing.type: Easing.InCubic }
    }

    Timer {
        interval: 720
        running: true
        onTriggered: {
            poof.finished();
            poof.destroy();
        }
    }
}
