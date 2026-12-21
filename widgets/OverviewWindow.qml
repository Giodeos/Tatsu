pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Overview para los diseños flotantes Nagare/Shima/Tama
//  Panel flotante separado de la barra, con borde completo.
//  Reutiliza OverviewPage (teclado, selección, arrastre).
//  Posición: centrado arriba (barra arriba, izquierda o
//  derecha) o centrado abajo (barra abajo).
//  Solo activo si Theme.barDesign !== "ryuketsu".
// ============================================================

PanelWindow {
    id: root

    screen: Quickshell.screens.find(s => s.name === Overview.screenName) ?? Quickshell.screens[0]

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: root.fade > 0

    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Overview.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Desenfoque del fondo detrás del velo (ajuste Desenfoque)
    BackgroundEffect.blurRegion: root.fade > 0 && Theme.blurStrength > 0 ? veilRegion : null
    Region {
        id: veilRegion
        item: veil
    }

    // Medidas proporcionales a la pantalla
    readonly property real u: Math.min(root.width, root.height) / 1440
    readonly property real pad: 14 * root.u

    // Solo con la barra abajo el panel sale abajo; en el resto, arriba
    readonly property string pos: Theme.barPosition
    readonly property bool atTop: root.pos !== "bottom"

    // Espacio de Krohnkite entre las ventanas y el borde (screenGap* = 10).
    // Si lo cambias en KWin, cámbialo aquí también.
    readonly property real winGap: 10

    // Donde empiezan las ventanas por el lado de la barra
    readonly property real barEdge: Theme.size.barHeight + Theme.size.barGap + root.winGap
    // Distancia del borde superior al panel
    readonly property real topEdge: root.pos === "top" ? root.barEdge : root.winGap
    readonly property real dy: root.atTop ? -1 : 1

    property real fade: Overview.shown && Theme.barDesign !== "ryuketsu" ? 1 : 0
    Behavior on fade {
        NumberAnimation {
            duration: Theme.anim.slow
            easing.type: Theme.anim.easing
        }
    }

    // ---------- Velo suave: clic fuera cierra ----------
    Rectangle {
        id: veil
        anchors.fill: parent
        color: Theme.alpha(Theme.background, 0.35)
        opacity: root.fade

        MouseArea {
            anchors.fill: parent
            onClicked: Overview.close()
        }
    }

    // ---------- Panel flotante ----------
    Rectangle {
        id: panel

        width: page.width + 2 * root.pad
        height: page.height + 2 * root.pad

        x: Math.round((root.width - panel.width) / 2)
        y: root.atTop ? root.topEdge : root.height - root.barEdge - panel.height

        radius: Theme.radius.md * root.u * 1.5
        color: Theme.alpha(Theme.surfaceContainer, 0.96)
        border.width: Theme.borderWidth
        border.color: Theme.primary
        opacity: Math.min(1, root.fade * 3)

        transform: Translate {
            y: (1 - root.fade) * root.dy * 24 * root.u
        }

        // Evita que un clic dentro del panel lo cierre
        MouseArea {
            anchors.fill: parent
        }

        OverviewPage {
            id: page
            x: root.pad
            y: root.pad
            unit: root.u
            contentW: root.width * 0.40
        }
    }
}
