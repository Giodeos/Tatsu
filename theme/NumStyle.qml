pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// ============================================================
//  Tatsu · NumStyle — estilo único de los números
//  (porcentajes, tiempos y datos). Siempre en la fuente de
//  números (Outfit, la del reloj).
//
//  Uso:  import qs.theme
//        font.family:    NumStyle.family
//        font.pixelSize: NumStyle.level.size
//        font.weight:    NumStyle.level.weight
//
//    level    15 · medio (500)   valor de una barra de nivel con
//                                título (Salida, apps, Entrada,
//                                Mouse, Brillo)
//    compact  13 · medio (500)   sobre barras verticales o
//                                columnas angostas (aviso OSD,
//                                volumen del reproductor)
//    list     13 · normal (400)  datos en lista o tabla
//                                (Más consumo)
//    detail   11 · normal (400)  tiempos y detalles pequeños
//                                (reproductor, uso bajo anillos)
//
//  Tamaños y pesos salen de la escala de Theme: si cambia la
//  escala, NumStyle la sigue.
// ============================================================

Singleton {
    id: root

    readonly property string family: Theme.font.clock

    readonly property QtObject level: QtObject {
        readonly property int size: Theme.font.md
        readonly property int weight: Theme.font.medium
    }

    readonly property QtObject compact: QtObject {
        readonly property int size: Theme.font.sm
        readonly property int weight: Theme.font.medium
    }

    readonly property QtObject list: QtObject {
        readonly property int size: Theme.font.sm
        readonly property int weight: Theme.font.regular
    }

    readonly property QtObject detail: QtObject {
        readonly property int size: Theme.font.xs
        readonly property int weight: Theme.font.regular
    }
}
