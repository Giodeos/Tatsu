import QtQuick
import qs.theme
import qs.widgets

// ============================================================
//  Tatsu · Diseño Tama
//  Como la barra contraída de ML4W: una sola cápsula centrada
//  en el borde que solo ocupa lo que necesita, con aire a los
//  lados del reloj (escritorios · reloj · sistema).
//  Crece sola si se agregan íconos.
//  Horizontal: reloj apilado (hora arriba, fecha abajo).
//  Vertical: reloj vertical.
//  Al pasar el mouse por los íconos del sistema sale el panel
//  con el contenido de ese ícono, alineado al final de la cápsula.
//  Al pasar el mouse por el reloj sale el calendario, centrado
//  bajo el reloj (clic en el reloj lo deja fijo).
// ============================================================

BarWindow {
    id: bar

    fullLength: false
    lengthHint: bar.vertical ? capsule.implicitHeight : capsule.implicitWidth

    // Aire de la cápsula (píxeles)
    readonly property int clockGapHorizontal: 200        // a cada lado del reloj (horizontal)
    readonly property int clockGapVertical: 200          // arriba y abajo del reloj (vertical)
    readonly property int endPadding: Theme.spacing.lg   // en las puntas (16)

    Island {
        id: capsule
        anchors.fill: parent
        vertical: bar.vertical
        round: false
        padding: bar.endPadding

        Grid {
            rows: bar.vertical ? -1 : 1
            columns: bar.vertical ? 1 : -1
            spacing: bar.vertical ? bar.clockGapVertical : bar.clockGapHorizontal
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter

            // Inicio: escritorios (el lanzador, más adelante)
            BarSection {
                vertical: bar.vertical

                LauncherButton {}

                Workspaces {
                    screenName: bar.modelData.name
                    vertical: bar.vertical
                }
            }

            // Reloj
            Clock {
                id: clock
                vertical: bar.vertical
                stacked: !bar.vertical
            }

            // Final: indicadores del sistema
            BarSection {
                vertical: bar.vertical

                SystemIndicators {
                    id: indicators
                    vertical: bar.vertical
                    onIconHovered: key => menu.tab = key
                }
            }
        }
    }

    // ---------- Panel del sistema ----------
    SystemMenuPopup {
        id: menu
        barWindow: bar
        target: indicators
        targetHovered: indicators.iconsHovered
        endMargin: bar.endPadding
    }

    // ---------- Calendario ----------
    CalendarPopup {
        barWindow: bar
        target: clock
        targetHovered: clock.hovered
        pinned: clock.pinned
    }
}