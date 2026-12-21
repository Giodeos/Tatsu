import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Ventana base de las barras flotantes (Nagare, Shima, Tama)
//  Se pega al borde elegido en settings.json (arriba, abajo,
//  izquierda o derecha) con una separación (bar.gap).
//  fullLength: true  → ocupa todo el borde (A y B)
//  fullLength: false → se centra y mide lo que su contenido (C)
//  La reserva de espacio la hace Exclusion.qml, no esta ventana.
// ============================================================

PanelWindow {
    id: win

    required property var modelData
    screen: modelData
    // Barra oculta: la ventana sigue (de ella cuelgan los paneles),
    // pero no se ve y los clics pasan a lo que hay debajo
    Binding { target: win.contentItem; property: "opacity"; value: BarPanels.barHidden ? 0 : 1 }
    Binding { target: win.contentItem; property: "enabled"; value: !BarPanels.barHidden }
    mask: BarPanels.barHidden ? noInput : null
    Region { id: noInput }

    property bool fullLength: true
    property int lengthHint: 100      // largo cuando no es fullLength

    readonly property string pos: Theme.barPosition
    readonly property bool vertical: Theme.barVertical
    readonly property int gap: Theme.size.barGap

    anchors {
        top: win.pos === "top" || (win.vertical && win.fullLength)
        bottom: win.pos === "bottom" || (win.vertical && win.fullLength)
        left: win.pos === "left" || (!win.vertical && win.fullLength)
        right: win.pos === "right" || (!win.vertical && win.fullLength)
    }
    margins {
        top: win.gap
        bottom: win.gap
        left: win.gap
        right: win.gap
    }

    implicitWidth: win.vertical ? Theme.size.barHeight : win.lengthHint
    implicitHeight: win.vertical ? win.lengthHint : Theme.size.barHeight

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Top

    // Desenfoque del fondo detrás de la barra (ajuste Desenfoque)
    BackgroundEffect.blurRegion: !BarPanels.barHidden && Theme.blurStrength > 0 && Theme.surfaceStyle !== "transparent" ? barRegion : null
    Region {
        id: barRegion
        width: win.width
        height: win.height
    }
}
