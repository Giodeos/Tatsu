import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme

// ============================================================
//  Tatsu · Panel desplegable al pasar el mouse
//  (diseños flotantes Nagare, Shima, Tama)
//  Es una CAPA de la shell transparente que ocupa el espacio
//  libre de la pantalla (KDE le descuenta la barra). Así su
//  borde del lado de la barra ES el borde de la barra, en las
//  4 posiciones, y el panel nunca puede subirse sobre ella.
//  · Sale hacia el escritorio según la posición de la barra.
//  · Su borde FINAL queda fijo, alineado con el final de la
//    barra (lado del logo); el panel crece hacia el otro lado.
//  · centered: true → el panel se centra sobre el target (reloj)
//    y los hexágonos brotan desde el centro del lado de la barra.
//  · pinned: true → queda abierto aunque el mouse salga.
//  · Separada de la barra lo mismo que la barra del borde del
//    monitor (bar.gap). Un "puente" invisible cubre ese espacio.
//  · Formación con hexágonos (formDuration): una onda brota
//    desde la esquina del logo, detrás se forma el panel y los
//    hexágonos se desvanecen. Se repite al cambiar de ícono.
//  · Al cerrar (150 ms después de sacar el mouse) se deshace en
//    hexágonos más rápido (closeDuration) y DEJA PASAR EL MOUSE
//    desde el primer instante: los demás elementos de la barra
//    responden enseguida. Solo se vuelve a abrir desde el target.
// ============================================================

PanelWindow {
    id: root

    required property Item target
    required property var barWindow
    property bool targetHovered: false
    property bool pinned: false
    property bool centered: false
    property bool wantsKeyboard: false
    property int gap: Theme.size.barGap
    property int padding: Theme.spacing.lg
    property int endMargin: Theme.spacing.lg
    default property alias content: inner.data

    readonly property string pos: Theme.barPosition
    readonly property bool vertical: Theme.barVertical
    readonly property int slide: 8
    readonly property int formDuration: 1500     // formación al abrir (ms)
    readonly property int closeDuration: 700     // deshacerse al cerrar (ms)

    // Abierto mientras el mouse esté en el target, el puente o el panel (o si está fijo)
    readonly property bool wanted: root.pinned || root.targetHovered || cardHover.hovered || bridgeHover.hovered

    // shown: se quiere abierto · armed: preparado y en pantalla
    property bool shown: false
    property bool armed: false

    // Aparición general (desvanecido + deslizamiento corto)
    property real progress: root.armed ? 1 : 0
    Behavior on progress {
        NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
    }

    // Formación con hexágonos: 0 = sin panel, 1 = panel formado
    property real form: 0
    NumberAnimation {
        id: formAnim
        target: root
        property: "form"
        easing.type: Easing.Linear
        onFinished: {
            // Terminó de deshacerse: ya se puede ocultar
            if (!root.shown && root.form <= 0) root.armed = false;
        }
    }

    // Lleva la formación hacia "to" desde donde vaya, a velocidad constante
    function animateForm(to) {
        formAnim.stop();
        formAnim.to = to;
        const full = to > root.form ? root.formDuration : root.closeDuration;
        formAnim.duration = Math.max(1, Math.round(Math.abs(to - root.form) * full));
        formAnim.start();
    }

    function startForm() {
        formAnim.stop();
        root.form = 0;
        root.animateForm(1);
    }

    function clamp01(v) {
        return Math.max(0, Math.min(1, v));
    }

    // Cuánto se ve el panel (fondo, borde y contenido)
    readonly property real reveal: root.clamp01((root.form - 0.35) / 0.45)

    onWantedChanged: {
        if (root.wanted) {
            closeTimer.stop();
            root.shown = true;
        } else {
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: 150
        onTriggered: root.shown = false
    }

    Timer {
        id: armTimer
        interval: 30
        onTriggered: {
            root.place();
            root.armed = true;
            root.startForm();
        }
    }

    onShownChanged: {
        if (root.shown) {
            root.place();
            if (root.armed) {
                // Se estaba deshaciendo: vuelve a formarse desde donde iba
                root.animateForm(1);
            } else {
                armTimer.restart();
            }
        } else {
            armTimer.stop();
            if (root.armed) {
                // Se deshace en hexágonos (ya sin atrapar el mouse)
                root.animateForm(0);
            }
        }
    }

    // Al cambiar de ícono: se recoloca y se vuelve a formar
    function reform() {
        root.place();
        if (root.armed) root.startForm();
    }

    // ---------- Posición a lo largo de la barra ----------
    property real endAlong: 0       // borde final (modo normal)
    property real centerAlong: 0    // centro del target (modo centered)

    function place() {
        const bw = root.barWindow;
        if (!bw || !root.target) return;
        const p = root.target.mapToItem(bw.contentItem, 0, 0);
        const scr = root.screen;
        if (!root.vertical) {
            const barX = bw.fullLength ? root.gap : Math.round((scr.width - bw.width) / 2);
            root.endAlong = barX + p.x + root.target.width + root.endMargin;
            root.centerAlong = barX + p.x + root.target.width / 2;
        } else {
            const barY = bw.fullLength ? root.gap : Math.round((scr.height - bw.height) / 2);
            root.endAlong = barY + p.y + root.target.height + root.endMargin;
            root.centerAlong = barY + p.y + root.target.height / 2;
        }
    }

    // Inicio del panel a lo largo de la barra (según su largo)
    function alongStart(len, limit) {
        const start = root.centered ? root.centerAlong - len / 2 : root.endAlong - len;
        return Math.max(root.gap, Math.min(Math.round(start), limit - root.gap - len));
    }

    // ---------- Ventana: espacio libre de la pantalla ----------
    // ExclusionMode.Normal: KDE la coloca SIN tapar la barra, así
    // su borde del lado de la barra es el borde de la barra.
    screen: root.barWindow.screen

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    visible: root.shown || root.armed || root.progress > 0.001

    // Abierto: solo el panel y el puente reciben el mouse.
    // Cerrándose: nada lo recibe (el mouse pasa a la barra).
    Item { id: noInput; width: 0; height: 0 }

    mask: Region {
        Region { item: root.shown ? card : noInput }
        Region { item: root.shown ? bridge : noInput }
    }

    WlrLayershell.namespace: "ryu-panel"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: root.shown && root.wantsKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // ---------- Puente entre la barra y el panel ----------
    Item {
        id: bridge
        x: root.pos === "left" ? 0
           : root.pos === "right" ? root.width - root.gap
           : card.x
        y: root.pos === "top" ? 0
           : root.pos === "bottom" ? root.height - root.gap
           : card.y
        width: root.vertical ? root.gap : card.width
        height: root.vertical ? card.height : root.gap

        HoverHandler { id: bridgeHover }
    }

    // ---------- Panel ----------
    Item {
        id: card

        width: Math.round(inner.width + root.padding * 2)
        height: Math.round(inner.height + root.padding * 2)

        // Lado de la barra: a "gap" del borde de la barra.
        // A lo largo: normal = borde final fijo; centered = centrado.
        x: root.vertical
           ? (root.pos === "left" ? root.gap : root.width - root.gap - card.width)
           : root.alongStart(card.width, root.width)
        y: root.vertical
           ? root.alongStart(card.height, root.height)
           : (root.pos === "top" ? root.gap : root.height - root.gap - card.height)

        opacity: root.progress

        // Entra deslizándose un poco desde la barra
        transform: Translate {
            readonly property real d: (1 - root.progress) * root.slide
            x: root.pos === "left" ? -d : root.pos === "right" ? d : 0
            y: root.pos === "top" ? -d : root.pos === "bottom" ? d : 0
        }

        HoverHandler { id: cardHover }

        // Fondo y borde (se forman detrás de los hexágonos)
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg
            color: Theme.panelBackground
            border.width: Theme.borderWidth
            border.color: Theme.barBorder
            opacity: root.reveal
        }

        // Contenido (siempre cargado; solo cambia su visibilidad)
        Item {
            id: inner
            x: root.padding
            y: root.padding
            width: childrenRect.width
            height: childrenRect.height
            opacity: root.reveal
        }

        // ---------- Hexágonos ----------
        Item {
            id: hexLayer
            anchors.fill: parent
            clip: true
            visible: root.form > 0 && root.form < 1

            readonly property real s: 34                       // tamaño de cada hexágono
            readonly property real cw: s * 0.86                // paso entre columnas
            readonly property real rh: s * 0.75                // paso entre filas
            readonly property int cols: Math.ceil(width / cw) + 2
            readonly property int rows: Math.ceil(height / rh) + 2
            // Origen de la onda: esquina del logo, o centro del lado
            // de la barra si el panel está centrado (reloj)
            readonly property real ox: root.centered && !root.vertical ? width / 2
                                     : (root.pos === "left" ? 0 : width)
            readonly property real oy: root.centered && root.vertical ? height / 2
                                     : (root.pos === "top" ? 0 : height)
            readonly property real diag: Math.max(1, Math.sqrt(width * width + height * height))
            readonly property string glyph: String.fromCodePoint(0xF02D8)

            Repeater {
                model: hexLayer.cols * hexLayer.rows

                Text {
                    required property int index

                    readonly property int r: Math.floor(index / hexLayer.cols)
                    readonly property int c: index % hexLayer.cols
                    readonly property real cx: (c - 0.5) * hexLayer.cw + (r % 2 ? hexLayer.cw / 2 : 0)
                    readonly property real cy: (r - 0.5) * hexLayer.rh
                    // Distancia al origen de la onda (0 cerca, 1 lejos)
                    readonly property real d: Math.sqrt(Math.pow(cx - hexLayer.ox, 2) + Math.pow(cy - hexLayer.oy, 2)) / hexLayer.diag
                    // Aparece con la onda…
                    readonly property real a: root.clamp01((root.form - d * 0.5) / 0.25)
                    // …y se desvanece cuando el panel ya está formado
                    readonly property real b: root.clamp01((root.form - 0.5 - d * 0.3) / 0.2)

                    x: cx - width / 2
                    y: cy - height / 2
                    text: hexLayer.glyph
                    font.family: Theme.font.icons
                    font.pixelSize: hexLayer.s
                    color: Theme.primary
                    scale: 0.3 + 0.7 * a
                    opacity: a * (1 - b) * 0.85
                }
            }
        }
    }
}