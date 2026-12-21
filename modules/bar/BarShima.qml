import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Diseño Shima
//  Tres cápsulas separadas que dejan ver el wallpaper entre
//  ellas. Cada isla crece con su contenido. Entre islas el
//  mouse pasa a las ventanas de abajo.
//  Al pasar el mouse por los íconos del sistema sale el panel
//  con el contenido de ese ícono, alineado al final de la isla.
//  Al pasar el mouse por el reloj sale el calendario, centrado
//  bajo la isla central (clic en el reloj lo deja fijo).
// ============================================================

BarWindow {
    id: bar

    fullLength: true

    mask: Region {
        Region { item: BarPanels.barHidden ? null : startIsland }
        Region { item: BarPanels.barHidden ? null : centerIsland }
        Region { item: BarPanels.barHidden ? null : endIsland }
    }

    // ---------- Isla de inicio: escritorios ----------
    Island {
        id: startIsland
        vertical: bar.vertical

        anchors.left: parent.left
        anchors.top: parent.top

        BarSection {
            vertical: bar.vertical

            LauncherButton {}

            Workspaces {
                screenName: bar.modelData.name
                vertical: bar.vertical
            }
        }
    }

    // ---------- Isla central: reloj ----------
    Island {
        id: centerIsland
        vertical: bar.vertical
        anchors.centerIn: parent

        Clock {
            id: clock
            vertical: bar.vertical
        }
    }

    // ---------- Isla final: indicadores del sistema ----------
    Island {
        id: endIsland
        vertical: bar.vertical

        anchors.right: parent.right
        anchors.bottom: parent.bottom

        BarSection {
            vertical: bar.vertical

            SystemIndicators {
                id: indicators
                vertical: bar.vertical
                onIconHovered: key => menu.tab = key
            }
        }
    }

    // ---------- Panel del sistema ----------
    SystemMenuPopup {
        id: menu
        barWindow: bar
        target: indicators
        targetHovered: indicators.iconsHovered
        endMargin: endIsland.padding
    }

    // ---------- Calendario ----------
    CalendarPopup {
        barWindow: bar
        target: clock
        targetHovered: clock.hovered
        pinned: clock.pinned
    }
}