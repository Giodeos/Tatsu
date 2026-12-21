import QtQuick
import qs.theme

// ============================================================
//  Tatsu · Capa de hexágonos (formación de paneles)
//  form: 0 = nada · 1 = formado.
//  La onda brota desde (ox, oy); detrás se forma el panel y
//  los hexágonos se desvanecen. Al bajar form, se deshace al
//  revés. Mismo efecto que los paneles flotantes (HoverPopup).
// ============================================================

Item {
    id: root

    property real form: 0
    property real ox: width        // origen de la onda (por defecto: arriba a la derecha)
    property real oy: 0
    property real s: 34            // tamaño de cada hexágono

    clip: true
    visible: root.form > 0 && root.form < 1

    readonly property real cw: s * 0.86                // paso entre columnas
    readonly property real rh: s * 0.75                // paso entre filas
    readonly property int cols: Math.ceil(width / cw) + 2
    readonly property int rows: Math.ceil(height / rh) + 2
    readonly property real diag: Math.max(1, Math.sqrt(width * width + height * height))
    readonly property string glyph: String.fromCodePoint(0xF02D8)

    function clamp01(v) {
        return Math.max(0, Math.min(1, v));
    }

    Repeater {
        model: root.visible ? root.cols * root.rows : 0

        Text {
            required property int index

            readonly property int r: Math.floor(index / root.cols)
            readonly property int c: index % root.cols
            readonly property real cx: (c - 0.5) * root.cw + (r % 2 ? root.cw / 2 : 0)
            readonly property real cy: (r - 0.5) * root.rh
            // Distancia al origen de la onda (0 cerca, 1 lejos)
            readonly property real d: Math.sqrt(Math.pow(cx - root.ox, 2) + Math.pow(cy - root.oy, 2)) / root.diag
            // Aparece con la onda…
            readonly property real a: root.clamp01((root.form - d * 0.5) / 0.25)
            // …y se desvanece cuando el panel ya está formado
            readonly property real b: root.clamp01((root.form - 0.5 - d * 0.3) / 0.2)

            x: cx - width / 2
            y: cy - height / 2
            text: root.glyph
            font.family: Theme.font.icons
            font.pixelSize: root.s
            color: Theme.primary
            scale: 0.3 + 0.7 * a
            opacity: a * (1 - b) * 0.85
        }
    }
}