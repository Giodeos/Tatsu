pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Lanzador · Anillos
//  Panal de hexágonos alrededor de un centro redondo.
//    Inicio     -> el logo al centro; favoritas, Carpetas y Todas alrededor
//    Búsqueda   -> el logo se va y queda la barra; los resultados en el anillo
//    Categoría  -> pasa al centro como círculo; sus apps en uno o más anillos
//  Siempre igual: Espacio o clic derecho = ver lo que tiene dentro (categorías,
//  subcarpetas, opciones de una app); Enter o clic izquierdo = abrir o lanzar
//  (una categoría no se abre). Esc, Retroceso o clic derecho en el centro = volver. Clic en el logo o Enter
//  sobre él: buscar. Izquierda/derecha recorren el anillo señalado dando toda la
//  vuelta; arriba/abajo pasan de un anillo a otro (abajo desde el primero: el centro).
//  La rueda del mouse recorre todo, anillo tras anillo, también dando la vuelta.
// ============================================================

Item {
    id: root

    property real u: 1
    property string query: ""
    property bool searching: false
    property var stack: []              // categorías abiertas (la última está al centro)
    property int current: -1            // -1 = el centro
    property point lastMouse: Qt.point(-1000, -1000)
    property real turnAcc: 0

    readonly property bool inSearch: root.searching || root.query !== ""
    readonly property var centerItem: root.stack.length > 0 ? root.stack[root.stack.length - 1] : null

    // ---------- Qué se muestra ----------
    readonly property var items: {
        if (root.query.trim() !== "") return Launcher.search(root.query, 18);
        if (root.centerItem) return Launcher.childrenOf(root.centerItem);
        return Launcher.rootItems;
    }

    // ---------- Medidas ----------
    readonly property real hexR: 100 * root.u                              // radio del hexágono
    readonly property real gap: 0.4 * root.hexR                               // aire entre hexágonos
    readonly property real d0: Math.sqrt(3) * root.hexR + root.gap        // distancia entre centros
    // Espacio libre alrededor del centro: lo que queda entre él y el hexágono más cercano
    readonly property real freeR: {
        if (root.slots.length === 0) return root.d0 * root.kAnim - 0.866 * root.hexR;
        let m = 1e9;
        root.slots.forEach(s => {
            const len = Math.hypot(s.ux, s.uy) * root.d0 * root.kAnim;
            const a = Math.atan2(-s.uy, -s.ux) * 180 / Math.PI;           // hacia el centro
            let b = ((a - 30) % 60 + 60) % 60;
            b = Math.min(b, 60 - b);                                       // respecto a su lado más cercano
            m = Math.min(m, len - 0.866 * root.hexR / Math.cos(b * Math.PI / 180));
        });
        return m;
    }
    property real coreR: Math.max(40 * root.u, root.freeR * 0.8)           // radio del logo o categoría
    Behavior on coreR { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }
    readonly property real bar: Theme.size.barHeight
    readonly property real padL: (Theme.barPosition === "left" ? root.bar : 0) + 30 * root.u
    readonly property real padR: (Theme.barPosition === "right" ? root.bar : 0) + 30 * root.u
    readonly property real padT: (Theme.barPosition === "top" ? root.bar : 0) + 60 * root.u
    readonly property real padB: (Theme.barPosition === "bottom" ? root.bar : 0) + 84 * root.u
    readonly property real areaW: root.width - root.padL - root.padR
    readonly property real areaH: root.height - root.padT - root.padB
    readonly property real cx: root.padL + root.areaW / 2
    readonly property real cy: root.padT + root.areaH / 2

    // Al buscar, el anillo se abre para que quepa la barra
    readonly property real kOpen: root.inSearch ? 1.7 : 1

    // Cuánto hay que achicar el panal para que quepan k anillos
    function fitFor(k, kk) {
        if (k <= 0) return 1;
        const d = root.d0 * kk;
        const fy = (root.areaH / 2) / (k * d + 0.866 * root.hexR);
        const fx = (root.areaW / 2) / (k * 0.866 * d + root.hexR);
        return Math.min(1, fy, fx);
    }

    // Cuántos anillos caben sin achicar demasiado; lo que sobra va en páginas
    readonly property int maxRings: {
        let k = 1;
        while (k < 5 && root.fitFor(k + 1, root.kOpen) >= 0.65) k++;
        return k;
    }
    readonly property int pageCap: 3 * root.maxRings * (root.maxRings + 1)
    readonly property int page: Math.floor(Math.max(0, root.current) / root.pageCap)
    readonly property int pages: Math.max(1, Math.ceil(root.items.length / root.pageCap))
    readonly property var shown: root.items.slice(root.page * root.pageCap, (root.page + 1) * root.pageCap)
    readonly property real reachX: root.slots.reduce((m, s) => Math.max(m, Math.abs(s.ux)), 0)
    readonly property real reachY: root.slots.reduce((m, s) => Math.max(m, Math.abs(s.uy)), 0)
    readonly property real fit: root.slots.length === 0 ? 1
        : Math.min(1, (root.areaH / 2) / (root.reachY * root.d0 * root.kOpen + 0.866 * root.hexR),
                      (root.areaW / 2) / (root.reachX * root.d0 * root.kOpen + root.hexR))

    property real fitAnim: root.fit
    Behavior on fitAnim { NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }
    property real kAnim: root.kOpen
    Behavior on kAnim { NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }
    readonly property real dist: root.d0 * root.kAnim * root.fitAnim

    // ---------- Casillas del panal ----------
    function ringCells(k) {
        const dirs = [[1, 0], [0, 1], [-1, 1], [-1, 0], [0, -1], [1, -1]];
        const out = [];
        let q = 0, r = -k;
        for (let s = 0; s < 6; s++)
            for (let i = 0; i < k; i++) {
                out.push({ q: q, r: r });
                q += dirs[s][0];
                r += dirs[s][1];
            }
        return out;
    }

    // Posiciones en unidades de d0. Con 1, 2, 3, 6 o más de 8: panal, anillo por anillo
    // (el último, si queda a medias, se reparte parejo). Con 4, 5, 7 u 8: un solo círculo
    // repartido parejo (arriba, derecha, abajo, izquierda...), abierto lo justo para que no se toquen.
    readonly property var slots: {
        const n = root.shown.length;
        const out = [];
        if (n === 4 || n === 5 || n === 7 || n === 8) {
            const rho = Math.max(1, (2 * root.hexR + root.gap) / (2 * Math.sin(Math.PI / n)) / root.d0);
            for (let i = 0; i < n; i++) {
                const a = -Math.PI / 2 + 2 * Math.PI * i / n;
                out.push({ ux: rho * Math.cos(a), uy: rho * Math.sin(a), ring: 1 });
            }
            return out;
        }
        const add = (c, k) => out.push({ ux: 0.866025 * c.q, uy: c.r + c.q / 2, ring: k });
        let left = n;
        let k = 1;
        while (left > 0) {
            const cells = root.ringCells(k);
            const c = Math.min(left, cells.length);
            if (c === cells.length) cells.forEach(x => add(x, k));
            else for (let i = 0; i < c; i++) add(cells[Math.round(i * cells.length / c) % cells.length], k);
            left -= c;
            k++;
        }
        return out;
    }

    // ---------- Acciones ----------
    function reset() {
        root.stack = [];
        root.query = "";
        root.searching = false;
        root.current = -1;
        root.turnAcc = 0;
        root.lastMouse = Qt.point(-1000, -1000);
    }

    function isBranch(item) {
        return item.type === "folders" || item.type === "all" || item.type === "group";
    }

    function enter(item, from) {
        root.stack = root.stack.concat([item]);
        root.query = "";
        root.searching = false;
        root.current = 0;
        root.lastMouse = Qt.point(-1000, -1000);
        if (from) flyer.start(item, from);
    }

    function back() {
        root.stack = root.stack.slice(0, -1);
        root.current = -1;
        root.lastMouse = Qt.point(-1000, -1000);
    }

    // Enter o clic izquierdo: abrir. Las categorías no se abren (solo se despliegan con Espacio o clic derecho)
    function activate(item) {
        if (!item || root.isBranch(item)) return;
        Launcher.activate(item);
    }

    // ¿Tiene algo adentro? Carpeta con subcarpetas, o app con opciones (nueva ventana, etc.)
    function hasSub(item) {
        if (!item) return false;
        if (item.type === "folder") {
            const kids = Launcher.subfolders[item.path];
            return kids === undefined || kids.length > 0;
        }
        if (item.type === "app") return [...item.entry.actions].length > 0;
        return false;
    }

    // Espacio o clic derecho: ver lo que tiene adentro
    function dive(item, from) {
        if (item && (root.isBranch(item) || root.hasSub(item))) root.enter(item, from);
    }

    // Clic o Enter en el centro: abre lo que está al centro (app o carpeta); sin nada, busca
    function centerAction() {
        const c = root.centerItem;
        if (!c) root.searching = true;
        else if (c.type === "app" || c.type === "folder") Launcher.activate(c);
    }

    function cellPoint(index) {
        const s = root.slots[index - root.page * root.pageCap];
        if (!s) return Qt.point(root.cx, root.cy);
        return Qt.point(root.cx + s.ux * root.dist, root.cy + s.uy * root.dist);
    }

    // Índices (de la página) de las casillas de un anillo, en el orden del reloj
    function ringList(r) {
        const out = [];
        root.slots.forEach((s, i) => { if (s.ring === r) out.push(i); });
        return out;
    }

    // Izquierda/derecha: recorre el anillo señalado dando toda la vuelta
    function stepRing(dir) {
        if (root.slots.length === 0) return;
        const base = root.page * root.pageCap;
        if (root.current < 0) {
            const first = root.ringList(1);
            root.current = base + (dir > 0 ? first[0] : first[first.length - 1]);
            return;
        }
        const here = root.current - base;
        const list = root.ringList(root.slots[here].ring);
        root.current = base + list[(list.indexOf(here) + dir + list.length) % list.length];
    }

    // Arriba/abajo: pasa de un anillo a otro (arriba = hacia afuera, abajo = hacia el centro)
    function moveRing(dir) {
        if (root.slots.length === 0) return;
        const base = root.page * root.pageCap;
        if (root.current < 0) {
            if (dir > 0) root.current = base + root.ringList(1)[0];
            return;
        }
        const here = root.current - base;
        const target = root.slots[here].ring + dir;
        if (target < 1) { root.current = -1; return; }
        const list = root.ringList(target);
        if (list.length === 0) return;
        const ang = Math.atan2(root.slots[here].uy, root.slots[here].ux);
        let best = list[0], bestDiff = 1e9;
        list.forEach(i => {
            let d = Math.abs(Math.atan2(root.slots[i].uy, root.slots[i].ux) - ang);
            d = Math.min(d, 2 * Math.PI - d);
            if (d < bestDiff) { bestDiff = d; best = i; }
        });
        root.current = base + best;
    }

    // Una casilla hacia adelante (1) o atrás (-1), dando toda la vuelta
    function step(dir) {
        const n = root.items.length;
        if (n === 0) return;
        root.current = root.current < 0 ? (dir > 0 ? 0 : n - 1) : (root.current + dir + n) % n;
    }

    // Rueda del mouse: una casilla por muesca
    function turn(delta) {
        root.turnAcc += delta;
        while (Math.abs(root.turnAcc) >= 120) {
            root.step(root.turnAcc < 0 ? 1 : -1);
            root.turnAcc -= 120 * (root.turnAcc < 0 ? -1 : 1);
        }
    }

    function handleKey(event) {
        const key = event.key;
        if (key === Qt.Key_Escape) {
            if (root.query !== "") { root.query = ""; root.current = 0; }
            else if (root.searching) root.searching = false;
            else if (root.stack.length > 0) root.back();
            else Launcher.close();
        } else if (key === Qt.Key_Right) root.stepRing(1);
        else if (key === Qt.Key_Left) root.stepRing(-1);
        else if (key === Qt.Key_Up) root.moveRing(1);
        else if (key === Qt.Key_Down) root.moveRing(-1);
        else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            const item = root.items[root.current];
            if (root.current < 0 || !item) {
                if (!root.inSearch) root.centerAction();
            } else root.activate(item);
        } else if (key === Qt.Key_Backspace) {
            if (root.query !== "") { root.query = root.query.slice(0, -1); root.current = 0; }
            else if (root.searching) root.searching = false;
            else if (root.stack.length > 0) root.back();
        } else if (key === Qt.Key_Space && root.query === "") {
            if (root.items[root.current]) root.dive(root.items[root.current], root.cellPoint(root.current));
        } else if (event.text.length === 1 && event.text >= " " && (root.query !== "" || event.text !== " ")
                   && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            root.searching = true;
            root.query += event.text;
            root.current = 0;
        }
    }

    function iconSource(name, fallback) {
        return String(name).startsWith("/") ? "file://" + name : Quickshell.iconPath(name, fallback);
    }

    // ---------- Hexágonos ----------
    Repeater {
        model: 90

        Item {
            id: cell
            required property int index
            readonly property var item: root.shown[cell.index]
            readonly property var slot: root.slots[cell.index]
            readonly property string key: cell.item ? cell.item.key : ""
            readonly property int at: root.page * root.pageCap + cell.index
            readonly property bool cur: root.current === cell.at
            readonly property bool sub: cell.item !== undefined && root.hasSub(cell.item)
            property real pop: 0

            onKeyChanged: if (cell.key !== "") { cell.pop = 0; popIn.restart(); }
            NumberAnimation { id: popIn; target: cell; property: "pop"; from: 0; to: 1; duration: Theme.anim.normal; easing.type: Theme.anim.easing }

            visible: cell.item !== undefined && cell.slot !== undefined && cell.pop > 0.01
            opacity: cell.pop
            width: 2 * root.hexR
            height: Math.sqrt(3) * root.hexR
            scale: root.fitAnim * (0.7 + 0.3 * cell.pop)
            x: cell.slot ? root.cx + cell.slot.ux * root.dist - cell.width / 2 : 0
            y: cell.slot ? root.cy + cell.slot.uy * root.dist - cell.height / 2 : 0
            Behavior on x { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }
            Behavior on y { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }

            Item {
                id: body
                anchors.fill: parent
                scale: cell.cur ? 1.07 : 1
                Behavior on scale { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }

                Shape {
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer

                    ShapePath {
                        strokeColor: cell.cur ? Theme.primary : Theme.alpha(Theme.primary, 0.45)
                        strokeWidth: cell.cur ? 3 : 1.4
                        fillColor: cell.cur ? Qt.tint(Theme.surfaceContainer, Theme.alpha(Theme.primary, 0.22))
                                            : Theme.alpha(Theme.surfaceContainer, 0.92)
                        PathPolyline {
                            path: {
                                const R = root.hexR, h = Math.sqrt(3) * R;
                                return [Qt.point(R / 2, 1), Qt.point(1.5 * R, 1), Qt.point(2 * R - 1, h / 2),
                                        Qt.point(1.5 * R, h - 1), Qt.point(R / 2, h - 1), Qt.point(1, h / 2), Qt.point(R / 2, 1)];
                            }
                        }
                    }
                }

                Image {
                    id: icon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.hexR * 0.3
                    width: root.hexR * 0.7
                    height: width
                    sourceSize: Qt.size(128, 128)
                    source: cell.item ? root.iconSource(cell.item.icon, "application-x-executable") : ""
                }

                RyuText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: root.hexR * 1.06
                    width: root.hexR * 1.3
                    height: root.hexR * 0.42
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignTop
                    wrapMode: Text.WordWrap
                    fontSizeMode: Text.Fit
                    minimumPixelSize: 8
                    elide: Text.ElideRight
                    lineHeight: 0.9
                    text: cell.item ? cell.item.name : ""
                    size: Math.max(11, Math.round(root.hexR * 0.19))
                    color: cell.cur ? Theme.clockText : Theme.alpha(Theme.clockText, 0.8)
                }

                // Tres puntos: tiene algo adentro (Espacio o clic derecho)
                Row {
                    visible: cell.sub
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - root.hexR * 0.2
                    spacing: root.hexR * 0.06
                    Repeater {
                        model: 3
                        Rectangle {
                            width: root.hexR * 0.055
                            height: width
                            radius: width / 2
                            color: cell.cur ? Theme.primary : Theme.alpha(Theme.clockText, 0.55)
                        }
                    }
                }

                // Corazón (solo apps): fija o quita de favoritas
                Text {
                    id: heart
                    readonly property bool full: cell.item !== undefined && cell.item.type === "app" && Launcher.isFavorite(cell.item.id)
                    visible: cell.cur && cell.item !== undefined && cell.item.type === "app"
                    x: parent.width * 0.68
                    y: parent.height * 0.05
                    text: String.fromCodePoint(heart.full ? 0xF02D1 : 0xF02D5)
                    font.family: Theme.font.icons
                    font.pixelSize: Math.max(13, Math.round(root.hexR * 0.2))
                    color: heart.full ? Theme.primary : Theme.clockText

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -4
                        onClicked: Launcher.toggleFavorite(cell.item.id)
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // Solo el hexágono responde, no el rectángulo que lo contiene
                containmentMask: QtObject {
                    function contains(point: point): bool {
                        const R = root.hexR;
                        const dx = Math.abs(point.x - R), dy = Math.abs(point.y - Math.sqrt(3) * R / 2);
                        return dy <= 0.866 * R && dx <= R - dy * 0.577;
                    }
                }
                onPositionChanged: mouse => {
                    const p = mapToItem(root, mouse.x, mouse.y);
                    if (root.lastMouse.x < -500) { root.lastMouse = p; return; }   // la primera vez no cuenta
                    if (p.x === root.lastMouse.x && p.y === root.lastMouse.y) return;
                    root.lastMouse = p;
                    root.current = cell.at;
                }
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        root.dive(cell.item, Qt.point(cell.x + cell.width / 2, cell.y + cell.height / 2));
                    else {
                        const q = mapToItem(heart, mouse.x, mouse.y);
                        if (heart.visible && q.x >= -8 && q.x <= heart.width + 8 && q.y >= -8 && q.y <= heart.height + 8)
                            Launcher.toggleFavorite(cell.item.id);
                        else root.activate(cell.item);
                    }
                }
                onWheel: wheel => root.turn(wheel.angleDelta.y)
            }
        }
    }

    // ---------- Centro: logo, categoría o barra de búsqueda ----------
    Item {
        id: core
        x: root.cx - width / 2
        y: root.cy - height / 2
        width: 2 * root.coreR
        height: width
        scale: root.fitAnim

        // Logo
        Image {
            anchors.fill: parent
            source: "file://" + Quickshell.shellDir + "/assets/logo/ryu-logo.png"
            fillMode: Image.PreserveAspectFit
            mipmap: true
            opacity: !root.inSearch && root.centerItem === null ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }
        }

        // Categoría abierta: su icono grande y su nombre, sin marco
        Item {
            id: badge
            anchors.fill: parent
            opacity: !root.inSearch && root.centerItem !== null && !flyer.running ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }

            Image {
                x: parent.width / 2 - width / 2
                y: root.coreR * 0.26
                width: root.coreR * 1.1
                height: width
                sourceSize: Qt.size(256, 256)
                source: root.centerItem ? root.iconSource(root.centerItem.icon, "folder") : ""
            }

            RyuText {
                y: root.coreR * 1.44
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: root.centerItem ? root.centerItem.name : ""
                size: Math.max(13, Math.round(root.coreR * 0.24))
                color: Theme.clockText
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            enabled: !root.inSearch
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPositionChanged: mouse => {
                const p = mapToItem(root, mouse.x, mouse.y);
                if (root.lastMouse.x < -500) { root.lastMouse = p; return; }
                if (p.x === root.lastMouse.x && p.y === root.lastMouse.y) return;
                root.lastMouse = p;
                root.current = -1;
            }
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) { if (root.centerItem) root.back(); }
                else root.centerAction();
            }
            onWheel: wheel => root.turn(wheel.angleDelta.y)
        }
    }

    // Barra de búsqueda (en lugar del logo)
    Rectangle {
        x: root.cx - width / 2
        y: root.cy - height / 2
        width: 340 * root.u
        height: 64 * root.u
        radius: height / 2
        color: Theme.alpha(Theme.shadow, 0.3)
        border.color: Theme.primary
        border.width: Math.max(1, 2 * root.u)
        opacity: root.inSearch ? 1 : 0
        visible: opacity > 0
        scale: 0.85 + 0.15 * opacity
        Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }

        RyuText {
            anchors.verticalCenter: parent.verticalCenter
            x: parent.height * 0.5
            width: parent.width - parent.height
            elide: Text.ElideLeft
            text: "→   " + (root.query !== "" ? root.query : "Buscar")
            size: Math.max(13, Math.round(26 * root.u))
            color: Theme.alpha(Theme.clockText, root.query !== "" ? 0.9 : 0.45)
        }
    }

    RyuText {
        visible: root.query !== "" && root.items.length === 0
        x: root.cx - width / 2
        y: root.cy + 52 * root.u
        text: "Sin resultados"
        size: Math.max(13, Math.round(22 * root.u))
        color: Theme.alpha(Theme.clockText, 0.8)
    }

    // Cuando hay más de una página
    RyuText {
        visible: root.pages > 1
        x: root.cx - width / 2
        y: root.height - root.padB + 18 * root.u
        text: (root.page + 1) + " / " + root.pages
        size: Math.max(12, Math.round(18 * root.u))
        color: Theme.alpha(Theme.clockText, 0.6)
    }

    // ---------- La categoría viaja al centro ----------
    Image {
        id: flyer
        property real fx: 0
        property real fy: 0
        property real size: 0
        readonly property bool running: fly.running

        visible: flyer.running
        x: flyer.fx - flyer.size / 2
        y: flyer.fy - flyer.size / 2
        width: flyer.size
        height: flyer.size
        sourceSize: Qt.size(256, 256)

        function start(item, from) {
            fly.stop();
            flyer.source = root.iconSource(item.icon, "folder");
            xAnim.from = from.x; xAnim.to = root.cx;
            yAnim.from = from.y; yAnim.to = root.cy - 0.19 * root.coreR * root.fitAnim;
            sAnim.from = root.hexR * 0.7 * root.fitAnim; sAnim.to = 1.1 * root.coreR * root.fitAnim;
            fly.start();
        }

        ParallelAnimation {
            id: fly
            NumberAnimation { id: xAnim; target: flyer; property: "fx"; duration: Theme.anim.slow; easing.type: Theme.anim.easing }
            NumberAnimation { id: yAnim; target: flyer; property: "fy"; duration: Theme.anim.slow; easing.type: Theme.anim.easing }
            NumberAnimation { id: sAnim; target: flyer; property: "size"; duration: Theme.anim.slow; easing.type: Theme.anim.easing }
        }
    }
}
