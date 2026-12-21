import QtQuick
import qs.theme
import qs.widgets

// ============================================================
//  Tatsu · Diseño Nagare
//  Como RyuBar: una sola barra flotante de borde a borde.
//  Inicio (workspaces) | centro (reloj) | final (sistema).
//  Horizontal arriba/abajo o vertical izquierda/derecha.
//  Los grupos se colocan con x/y (no con anclas) para que el
//  cambio horizontal ↔ vertical en vivo no los deje perdidos.
//  Al pasar el mouse por los íconos del sistema sale el
//  panel del sistema (pestañas Sistema · Sonido · Bluetooth · Red).
//  Al pasar el mouse por el reloj sale el calendario
//  (clic en el reloj lo deja fijo).
// ============================================================

BarWindow {
    id: bar

    fullLength: true

    Rectangle {
        id: body
        anchors.fill: parent
        radius: Theme.radius.lg
        color: Theme.barBackground
        border.width: Theme.borderWidth
        border.color: Theme.barBorder

        readonly property int margin: Theme.spacing.lg

        // ---------- Inicio: escritorios ----------
        BarSection {
            id: startSection
            vertical: bar.vertical

            x: bar.vertical ? Math.round((body.width - width) / 2) : body.margin
            y: bar.vertical ? body.margin : Math.round((body.height - height) / 2)

            LauncherButton {}

            Workspaces {
                screenName: bar.modelData.name
                vertical: bar.vertical
            }
        }

        // ---------- Centro: reloj ----------
        Clock {
            id: clock
            anchors.centerIn: parent
            vertical: bar.vertical
        }

        // ---------- Final: indicadores del sistema ----------
        BarSection {
            id: endSection
            vertical: bar.vertical

            x: bar.vertical ? Math.round((body.width - width) / 2) : body.width - width - body.margin
            y: bar.vertical ? body.height - height - body.margin : Math.round((body.height - height) / 2)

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
    }

    // ---------- Calendario ----------
    CalendarPopup {
        barWindow: bar
        target: clock
        targetHovered: clock.hovered
        pinned: clock.pinned
    }
}