import QtQuick
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Panel del calendario (diseños flotantes Nagare, Shima, Tama)
//  Centrado sobre el reloj; se forma con hexágonos que brotan
//  desde el centro del lado de la barra.
//  Uso:
//    CalendarPopup {
//        barWindow: bar
//        target: reloj
//        targetHovered: reloj.hovered
//        pinned: reloj.pinned
//    }
//  Al abrirse vuelve siempre al mes actual.
//  Le avisa al reloj (target.open) que el calendario está
//  abierto, para que muestre la fecha larga.
// ============================================================

HoverPopup {
    id: root

    centered: true
    wantsKeyboard: page.wantsKeyboard
    onShownChanged: if (root.shown) PanelLog.note("Calendario")   // vigía (5.7)

    Binding {
        target: root.target
        property: "open"
        value: root.shown
    }

    CalendarPage {
        id: page
        open: root.shown
    }
}