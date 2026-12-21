import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Barra de una pantalla
//  Carga el diseño elegido en settings.json (bar.design):
//    "ryuketsu"    → Ryūketsu (por defecto)
//    "nagare"    → Nagare
//    "shima"    → Shima
//    "tama" → Tama
//  Cualquier otro valor usa el Ryūketsu.
//  Al cambiar el ajuste, la barra se reemplaza en vivo.
//
//  Notificaciones (4.17): en Ryūketsu salen de la bolsa del
//  lado derecho del marco (Ryuketsu.qml); en Nagare, Shima y Tama, de una
//  capa aparte (widgets/NotificationPopups.qml). Solo en la
//  pantalla principal.
//
//  Avisos de volumen/brillo (4.9): en Ryūketsu, bolsa de un
//  borde lateral del marco (Ryuketsu.qml); en Nagare, Shima y Tama, capa
//  aparte (widgets/OsdPopup.qml). Solo en la pantalla principal.
//  En todos los diseños, el mouse en ese borde abre el aviso
//  (widgets/OsdEdge.qml).
//
//  Modo Gaming (4.21): se quitan barra, marco y reservas de
//  espacio. Quedan las capas sueltas de avisos y notificaciones.
// ============================================================

Scope {
    id: root

    required property var modelData

    readonly property string design: Theme.barDesign
    readonly property bool floating: design === "nagare" || design === "shima" || design === "tama"
    readonly property bool gaming: GamingMode.active

    // ---------- Ryūketsu + sus cuatro franjas de reserva ----------
    // El borde con la barra reserva su alto; los otros, el grosor del marco.
    function edgeSize(edge) {
        return Theme.barPosition === edge && !BarPanels.barHidden ? Theme.size.barHeight : Theme.size.frame;
    }

    LazyLoader {
        active: !root.floating && !root.gaming

        Scope {
            Ryuketsu {
                modelData: root.modelData
            }
            Exclusion {
                screen: root.modelData
                edge: "top"
                size: root.edgeSize("top")
            }
            Exclusion {
                screen: root.modelData
                edge: "bottom"
                size: root.edgeSize("bottom")
            }
            Exclusion {
                screen: root.modelData
                edge: "left"
                size: root.edgeSize("left")
            }
            Exclusion {
                screen: root.modelData
                edge: "right"
                size: root.edgeSize("right")
            }
        }
    }

    // ---------- Nagare, Shima y Tama: barras flotantes ----------
    LazyLoader {
        active: root.design === "nagare" && !root.gaming
        BarNagare {
            modelData: root.modelData
        }
    }

    LazyLoader {
        active: root.design === "shima" && !root.gaming
        BarShima {
            modelData: root.modelData
        }
    }

    LazyLoader {
        active: root.design === "tama" && !root.gaming
        BarTama {
            modelData: root.modelData
        }
    }

    // Reserva de espacio de las flotantes: separación + alto de la barra
    LazyLoader {
        active: root.floating && !root.gaming && !BarPanels.barHidden
        Exclusion {
            screen: root.modelData
            edge: Theme.barPosition
            size: Theme.size.barGap + Theme.size.barHeight
        }
    }

    // Globos de notificación de las flotantes (pantalla principal)
    LazyLoader {
        active: (root.floating || root.gaming) && Notifications.isMainScreen(root.modelData)
        NotificationPopups {
            modelData: root.modelData
        }
    }

    // Avisos de volumen/brillo de las flotantes (pantalla principal)
    LazyLoader {
        active: (root.floating || root.gaming) && Notifications.isMainScreen(root.modelData)
        OsdPopup {
            modelData: root.modelData
        }
    }

    // Reproductor de las flotantes (4.12); en Ryūketsu va en el marco
    LazyLoader {
        active: root.floating && !root.gaming
        PlayerPopup {
            modelData: root.modelData
        }
    }

    // Borde que abre el aviso (todos los diseños, pantalla principal)
    LazyLoader {
        active: !root.gaming && Notifications.isMainScreen(root.modelData)
        OsdEdge {
            modelData: root.modelData
        }
    }
}