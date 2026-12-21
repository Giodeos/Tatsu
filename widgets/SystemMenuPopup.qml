import QtQuick
import Quickshell
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Panel del sistema (diseños flotantes Nagare, Shima, Tama)
//  Muestra SOLO el contenido del ícono señalado (sin
//  pestañas): Sistema, Sonido, Bluetooth o Red. Al pasar a
//  otro ícono, el panel se vuelve a armar con hexágonos con
//  el nuevo contenido.
//  Uso:
//    SystemMenuPopup {
//        barWindow: bar
//        target: indicadores
//        targetHovered: indicadores.iconsHovered
//        endMargin: distancia de los íconos al final de la barra
//    }
//  y en los indicadores: onIconHovered: key => popup.tab = key
//  En Red pide el teclado (para la contraseña del Wi-Fi).
// ============================================================

HoverPopup {
    id: root

    property string tab: "pul"
    property int contentWidth: 340

    wantsKeyboard: root.tab === "net"

    // Panel abierto con el teclado (solo en el monitor del mouse)
    readonly property string keyTab: BarPanels.screenName === root.barWindow.screen.name ? BarPanels.tab : ""
    pinned: root.keyTab !== ""
    onKeyTabChanged: if (root.keyTab !== "") root.tab = root.keyTab

    onTabChanged: if (root.shown) root.reform()

    SystemMenuPage {
        current: root.tab
        contentWidth: root.contentWidth
        // Carga el contenido mientras el panel se prepara (antes de animar)
        opacity: root.visible ? 1 : 0
    }
}