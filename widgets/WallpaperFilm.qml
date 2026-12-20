pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import qs.theme
import qs.services

// ============================================================
//  Ryu Shell · Diseño E · Cinta de película
//  Cinta flexible: el fondo central grande y de frente, una
//  curva suave a cada lado y fotogramas pequeños y rectos que
//  salen desde detrás del marco o de la barra. Al abrir sale
//  pequeña y recta y luego toma su forma. Las perforaciones de
//  arriba corren a la izquierda y las de abajo a la derecha.
// ============================================================

Item {
    id: root

    property real u: 1

    // ---------- Medidas de diseño (la pantalla mide 680 unidades) ----------
    readonly property real unit: root.width / 680
    readonly property real scaleV: 1.12
    readonly property real frameH: 108 * root.scaleV                 // alto del fotograma
    readonly property real frameL: Math.round(root.frameH * 16 / 9 + 12)  // largo de un fotograma (16:9 + separación)
    readonly property real bandH: 2 * 80 * root.scaleV               // alto de la cinta
    // Largo de cinta que hace falta para llegar a los bordes de la pantalla
    readonly property real reach: root.lengthFor(345)

    readonly property int pool: Math.ceil(2 * root.reach / root.frameL) + 3
    readonly property real step: 1
    readonly property int count: Wallpapers.images.length

    property int target: 0
    property real position: 0
    property real intro: 0
    property real wheelRest: 0
    property bool cursorVisible: false
    property int hoveredAt: -1
    readonly property string centerPath: Wallpapers.images[root.target] ?? ""
    readonly property url shaders: "file://" + Quickshell.shellDir + "/widgets/shaders/"

    // ---------- Perforaciones ----------
    readonly property real holeW: 17
    readonly property real holeH: 12 * root.scaleV
    readonly property real holePitch: 28
    readonly property int holeTime: 900                 // ms por perforación (menos = más rápido)
    property real roll: 0

    NumberAnimation on roll {
        from: 0
        to: 1
        duration: root.holeTime
        loops: Animation.Infinite
        running: root.visible && root.intro > 0
    }

    // ---------- Forma de la cinta (igual que en film.vert) ----------
    function sizeAt(s) {
        const a = Math.max(0, Math.abs(s) - 80) / 280;
        return 0.40 + 0.60 * Math.exp(-Math.pow(a, 1.6));
    }

    function foldAt(s) {
        const d = (Math.abs(s) - 400) / 210;
        return 1 - 0.62 * Math.exp(-d * d);
    }

    // Tabla: distancia en pantalla para cada unidad de cinta
    readonly property var screenX: {
        const list = [0];
        let x = 0;
        for (let s = 0; s < 2000; s++) {
            x += root.sizeAt(s + 0.5) * root.foldAt(s + 0.5);
            list.push(x);
        }
        return list;
    }

    function lengthFor(x) {
        const t = root.screenX;
        let s = 0;
        while (s < t.length - 1 && t[s] < x) s++;
        return s + 20;
    }

    // Del ratón (zona de dibujo) a la cinta plana, en unidades de diseño
    function unbend(px, py) {
        const t = root.screenX;
        const goal = Math.abs(px - root.width / 2) / root.unit;
        let lo = 0, hi = t.length - 1;
        while (hi - lo > 1) {
            const mid = (lo + hi) >> 1;
            if (t[mid] < goal) lo = mid; else hi = mid;
        }
        const a = lo + (goal - t[lo]) / Math.max(0.0001, t[hi] - t[lo]);
        const s = px < root.width / 2 ? -a : a;
        const k = root.sizeAt(s);
        const y = (py - curve.height / 2 + 46 * (1 - k) / 0.6 * root.unit) / k / root.unit;
        return Qt.point(s, y);
    }

    // Fotograma que está bajo el puntero
    function cardAt(p) {
        for (let i = 0; i < cards.count; i++) {
            const c = cards.itemAt(i);
            if (!c || c.path === "") continue;
            const mid = (c.x + c.width / 2 - strip.width / 2) / root.unit;
            if (Math.abs(p.x - mid) <= (root.frameL - 12) / 2 && Math.abs(p.y) <= root.frameH / 2)
                return c;
        }
        return null;
    }

    // ---------- Navegación ----------
    Behavior on position {
        id: glide
        NumberAnimation { duration: 480; easing.type: Easing.OutCubic }
    }

    function goTo(index) {
        root.target = Math.max(0, Math.min(root.count - 1, index));
        root.position = root.target;
    }

    function scrollBy(amount) {
        root.wheelRest += amount;
        const whole = Math.trunc(root.wheelRest);
        if (whole === 0) return;
        root.wheelRest -= whole;
        root.goTo(root.target + whole);
    }

    // Solo hay una fila: subir pasa a la barra
    function moveRow(delta) {
        return delta > 0;
    }

    function activate() {
        if (root.centerPath !== "") Wallpapers.apply(root.centerPath);
    }

    function toggleFavorite() {
        Wallpapers.toggleFavorite(root.centerPath);
    }

    function toggleExcluded() {
        Wallpapers.toggleExcluded(root.centerPath);
    }

    // Se abre centrada en el fondo que está puesto
    function enter() {
        glide.enabled = false;
        root.goTo(Math.max(0, Wallpapers.images.indexOf(Wallpapers.current)));
        glide.enabled = true;
        root.wheelRest = 0;
        appear.stop();
        root.intro = 0;
        appear.to = 1;
        appear.duration = 900;
        appear.start();
    }

    function leave() {
        appear.stop();
        appear.to = 0;
        appear.duration = 300;
        appear.start();
    }

    NumberAnimation {
        id: appear
        target: root
        property: "intro"
        easing.type: Easing.InOutCubic
    }

    // Borde de arriba de la cinta (el selector pone su barra justo encima)
    readonly property real stripTop: root.height / 2 - root.height * 0.03 - 80 * root.scaleV * root.unit

    // Primero sale pequeña y recta (0 → 0.4), luego toma la forma (0.4 → 1)
    readonly property real slide: Math.min(1, root.intro / 0.4)
    readonly property real grow: Math.max(0, (root.intro - 0.4) / 0.6)

    // ---------- Cinta plana (se dibuja oculta y luego se dobla) ----------
    Item {
        id: strip
        width: Math.round(2 * root.reach * root.unit)
        height: Math.round(root.bandH * root.unit)
        // Se ve solo a través de la curva (hideSource)

        Rectangle {
            anchors.fill: parent
            color: "#07070b"
        }

        // Cuadritos blancos: fila 0 (arriba) a la izquierda, fila 1 (abajo) a la derecha
        Repeater {
            model: 2

            Item {
                id: holes

                required property int index
                readonly property real pitch: root.holePitch * root.unit
                readonly property real shift: (holes.index === 0 ? 1 - root.roll : root.roll) * holes.pitch

                width: strip.width
                height: root.holeH * root.unit
                y: (holes.index === 0 ? (80 - 73) : (80 + 61)) * root.scaleV * root.unit

                Row {
                    x: holes.shift - holes.pitch
                    spacing: holes.pitch - root.holeW * root.unit

                    Repeater {
                        model: Math.max(0, Math.ceil(strip.width / holes.pitch) + 2)

                        Rectangle {
                            width: root.holeW * root.unit
                            height: root.holeH * root.unit
                            radius: 3 * root.unit
                            color: "#dcd9e8"
                        }
                    }
                }
            }
        }

        Repeater {
            id: cards
            model: root.pool

            Item {
                id: card

                required property int index

                // Imagen que le toca: la más cercana al centro de las suyas
                readonly property int at: card.index + root.pool * Math.round((root.position - card.index) / root.pool)
                readonly property real away: card.at - root.position
                readonly property string path: card.at >= 0 && card.at < root.count ? Wallpapers.images[card.at] ?? "" : ""
                readonly property bool middle: card.at === root.target
                readonly property bool hovered: root.hoveredAt === card.at
                readonly property bool chosen: card.path !== "" && Wallpapers.current === card.path
                readonly property bool favorite: Wallpapers.favorites.indexOf(card.path) >= 0
                readonly property bool excluded: Wallpapers.excluded.indexOf(card.path) >= 0

                width: (root.frameL - 12) * root.unit
                height: root.frameH * root.unit
                x: strip.width / 2 + card.away * root.frameL * root.unit - card.width / 2
                y: (strip.height - card.height) / 2
                visible: card.path !== "" && Math.abs(card.away * root.frameL) < root.reach + root.frameL

                // Forma con esquinas redondeadas
                Item {
                    id: mask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    Rectangle {
                        anchors.fill: parent
                        radius: 12 * root.unit
                        color: "black"
                    }
                }

                Item {
                    id: content
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.surfaceContainerHigh
                    }

                    Image {
                        anchors.fill: parent
                        source: Wallpapers.imageUrl(card.path)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        retainWhileLoading: true
                        sourceSize.height: Math.round(card.height)
                        smooth: true
                    }

                    // Si es un video, el central se reproduce
                    VideoPreview {
                        anchors.fill: parent
                        path: card.path
                        playing: card.middle && root.visible && Wallpapers.shown
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: content
                    opacity: card.excluded ? 0.7 : 1
                    maskEnabled: true
                    maskSource: mask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Rectangle {
                    readonly property bool marked: card.chosen || card.hovered || (root.cursorVisible && card.middle)
                    anchors.fill: parent
                    radius: 12 * root.unit
                    color: "transparent"
                    border.width: marked ? Math.max(2, Math.round(1.4 * root.unit)) : 0
                    border.color: Theme.primary
                }

                // Fondo apagado para la rotación
                Text {
                    anchors.centerIn: parent
                    visible: card.excluded
                    text: ""
                    font.family: Theme.font.icons
                    font.pixelSize: Math.round(card.height * 0.16)
                    color: Theme.surfaceText
                }

                VideoBadge {
                    path: card.path
                    width: Math.round(card.height * 0.10)
                    x: parent.width - width - card.height * 0.06
                    y: parent.height - height - card.height * 0.06
                }

                // Corazón: en el central, y en los favoritos
                Rectangle {
                    visible: card.favorite || card.middle
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - height - card.height * 0.05
                    width: Math.round(card.height * 0.13)
                    height: width
                    radius: width / 2
                    color: Theme.alpha(Theme.surfaceContainer, 0.82)

                    Text {
                        anchors.centerIn: parent
                        text: card.favorite ? "" : ""
                        font.family: Theme.font.icons
                        font.pixelSize: Math.round(parent.width * 0.48)
                        color: card.favorite ? Theme.primary : Theme.surfaceText
                    }
                }
            }
        }
    }

    ShaderEffectSource {
        id: flat
        sourceItem: strip
        hideSource: true
        live: true
        smooth: true
        mipmap: true
        visible: false
    }

    // ---------- Zona de dibujo: recortada para salir desde detrás del marco o la barra ----------
    // Ryūketsu: la cinta empieza justo después de su línea de color (la línea queda intacta).
    // Barras flotantes a un lado: la cinta empieza después de la barra.
    function edgeFor(side) {
        const marco = Theme.barDesign === "ryuketsu";
        const barHere = Theme.barVertical && Theme.barPosition === side;
        if (marco) return (barHere ? Theme.size.barHeight : Theme.size.frame) + Theme.borderWidth;
        return barHere ? Theme.size.barHeight + Theme.size.barGap + Theme.size.frame : 0;
    }
    readonly property real edgeLeft: root.edgeFor("left")
    readonly property real edgeRight: root.edgeFor("right")

    Item {
        id: clipZone
        x: root.edgeLeft
        width: root.width - root.edgeLeft - root.edgeRight
        height: parent.height
        clip: true
        visible: root.intro > 0.01

        ShaderEffect {
            id: curve
            // Al abrir, la cinta pequeña y recta entra desde detrás del borde izquierdo
            x: -root.edgeLeft - (1 - root.slide) * root.width
            width: root.width
            height: root.bandH * root.unit * 2.2
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: -root.height * 0.03

            property var source: flat
            property real flatW: strip.width
            property real flatH: strip.height
            property real unit: root.unit
            property real itemW: curve.width
            property real itemH: curve.height
            property real grow: root.grow

            mesh: GridMesh { resolution: Qt.size(320, 2) }
            vertexShader: root.shaders + "film.vert.qsb"
            fragmentShader: root.shaders + "film.frag.qsb"
        }
    }

    // Ratón: se calcula sobre la cinta doblada
    MouseArea {
        id: pointer
        x: 0
        y: curve.y
        width: curve.width
        height: curve.height
        enabled: root.intro > 0.99
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: root.hoveredAt >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor

        // Solo responde sobre la cinta; fuera de ella el clic cierra el selector
        containmentMask: QtObject {
            function contains(point: point): bool {
                if (point.x < root.edgeLeft || point.x > root.width - root.edgeRight) return false;
                const p = root.unbend(point.x, point.y);
                return Math.abs(p.y) <= root.bandH / 2;
            }
        }

        onPositionChanged: mouse => {
            const c = root.cardAt(root.unbend(mouse.x, mouse.y));
            root.hoveredAt = c ? c.at : -1;
        }
        onExited: root.hoveredAt = -1
        onClicked: mouse => {
            const p = root.unbend(mouse.x, mouse.y);
            const c = root.cardAt(p);
            if (!c) return;
            // Corazón: abajo al centro del fotograma
            const mid = (c.x + c.width / 2 - strip.width / 2) / root.unit;
            const size = root.frameH * 0.13;
            const heart = (c.middle || c.favorite)
                && Math.abs(p.x - mid) <= size / 2
                && p.y >= root.frameH / 2 - root.frameH * 0.05 - size
                && p.y <= root.frameH / 2 - root.frameH * 0.05;
            if (mouse.button === Qt.RightButton) Wallpapers.toggleExcluded(c.path);
            else if (heart) Wallpapers.toggleFavorite(c.path);
            else if (c.middle) Wallpapers.apply(c.path);
            else root.goTo(c.at);
        }
    }

    // Nombre y posición
    Column {
        anchors.top: clipZone.top
        anchors.topMargin: curve.y + curve.height / 2 + root.frameH * 0.62 * root.unit + root.bandH * 0.12 * root.unit
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Math.round(4 * root.u)
        opacity: root.grow
        visible: root.count > 0

        RyuText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.frameL * root.unit
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle
            text: Wallpapers.nameOf(root.centerPath)
            size: Math.round(22 * root.u)
            color: Theme.clockText
        }

        RyuText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (root.target + 1) + " / " + root.count
            size: Math.round(17 * root.u)
            color: Theme.clockText
            opacity: 0.7
        }
    }
}
