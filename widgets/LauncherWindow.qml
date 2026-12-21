pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Lanzador · Rueda «Constelación del dragón»
//  Solo el fondo, oscurecido. Mouse: señalar despliega, clic
//  abre, la rueda del mouse gira. Teclado: escribir busca,
//  ← → mueven, ↑ entra en la rama, ↓ vuelve, Enter abre, Esc.
//
//  Tres estilos: Anillos (LauncherHive, el principal), Cuadrícula
//  (LauncherGrid) y esta Rueda. Se abre el último usado; el botón
//  de abajo o Tab cambian de estilo.
//
//  Cada rama se abre desde su hexágono hacia el espacio libre
//  y muestra todos sus elementos: primero intenta nodos largos
//  y separados; solo si no caben, los acerca. Ningún hexágono
//  pisa a otro ni queda encima de una línea.
// ============================================================

PanelWindow {
    id: root

    screen: Quickshell.screens.find(s => s.name === Launcher.screenName) ?? Quickshell.screens[0]

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Launcher.shown || stage.opacity > 0

    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Launcher.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Desenfoque del fondo detrás del velo (KWin 6.7+ y Quickshell 0.3+)
    BackgroundEffect.blurRegion: Launcher.shown && Theme.blurStrength > 0 ? blurArea : null
    Region {
        id: blurArea
        item: stage
    }

    readonly property real u: Math.min(root.width / 2560, root.height / 1440)
    readonly property real hexSize: 160     // tamaño normal de los hexágonos
    readonly property real coreSize: 230    // círculo del logo

    property string query: ""
    property var path: []                   // índice señalado en cada nivel
    property var full: [[], [], [], []]     // elementos de cada nivel
    property color accent: Theme.primary
    // Para no señalar sin querer cuando la rueda se mueve bajo el mouse quieto
    property point lastMouse: Qt.point(-1000, -1000)

    readonly property int depth: root.full[3].length > 0 ? 3 : root.full[2].length > 0 ? 2
        : root.full[1].length > 0 ? 1 : 0

    readonly property var pointedItem: {
        const d = root.path.length - 1;
        return d < 0 ? null : root.full[d][root.path[d]] ?? null;
    }

    // ---------- Contenido de los niveles ----------
    function rebuild() {
        const levels = [[], [], [], []];
        levels[0] = root.query.trim() !== "" ? Launcher.search(root.query) : Launcher.rootItems;
        for (let d = 0; d < 3 && d < root.path.length; d++) {
            const item = levels[d][root.path[d]];
            if (!item) break;
            levels[d + 1] = Launcher.childrenOf(item);
        }
        root.full = levels;
    }

    function point(level, index) {
        if (root.path[level] === index && root.path.length === level + 1) return;
        root.path = root.path.slice(0, level).concat([index]);
        root.rebuild();
    }

    function reset() {
        root.path = [];
        root.rebuild();
        if (root.query.trim() !== "" && root.full[0].length > 0) root.point(0, 0);
    }

    // Gira al siguiente (1) o al anterior (-1) dentro de un nivel
    function step(level, direction) {
        const count = root.shownCount(level);
        if (count === 0) return;
        if (root.path.length <= level) root.point(level, direction > 0 ? 0 : count - 1);
        else root.point(level, (root.path[level] + direction + count) % count);
    }

    // Muchos mouse y touchpads mandan pasos pequeños: se acumulan
    property real turned: 0
    function turn(level, delta) {
        root.turned += delta;
        if (Math.abs(root.turned) < 120) return;
        root.step(level, root.turned < 0 ? 1 : -1);
        root.turned = 0;
    }

    // Solo cuenta si el mouse de verdad se movió
    function hover(level, index, at) {
        // Al abrir, un hexágono puede aparecer bajo el mouse quieto: eso no cuenta
        if (root.lastMouse.x < -999) { root.lastMouse = at; return; }
        if (Math.abs(at.x - root.lastMouse.x) + Math.abs(at.y - root.lastMouse.y) < 3) return;
        root.lastMouse = at;
        root.point(level, index);
    }

    function activate(level, index) {
        const item = root.full[level][index];
        if (!item || !Launcher.activate(item)) root.point(level, index);
    }

    // ---------- Distribución en pantalla ----------
    readonly property var layout: root.arrange(root.full, root.path, root.width, root.height, root.query !== "")

    function shownCount(level) {
        return Math.min(root.full[level].length, root.layout.levels[level].length);
    }

    function shownIndex(level) {
        if (root.path.length <= level) return -1;
        return root.path[level] < root.shownCount(level) ? root.path[level] : -1;
    }

    // Distancia de un punto (px, py) al segmento a-b
    function segDist(ax, ay, bx, by, px, py) {
        const dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy;
        const t = l > 0 ? Math.max(0, Math.min(1, ((px - ax) * dx + (py - ay) * dy) / l)) : 0;
        return Math.hypot(ax + t * dx - px, ay + t * dy - py);
    }

    function arrange(full, path, W, H, searching) {
        const empty = { center: Qt.point(W / 2, H / 2), size: 0, sizes: [0, 0, 0, 0], core: 0, levels: [[], [], [], []], ctrls: [[], [], [], []], hubs: [] };
        if (W <= 0 || H <= 0) return empty;
        let best = null;
        for (let scale = 1; scale >= 0.55; scale -= 0.09) {
            best = root.tryArrange(full, path, W, H, searching, scale, false);
            if (best) return best;
        }
        return root.tryArrange(full, path, W, H, searching, 0.55, true);
    }

    // Lo ya calculado de cada rama se guarda: al señalar algo solo se recalcula lo que cambió
    property var memo: ({})
    function remember(key, make) {
        if (root.memo[key] === undefined) {
            if (Object.keys(root.memo).length > 300) root.memo = ({});
            root.memo[key] = make();
        }
        return root.memo[key];
    }

    function tryArrange(full, path, W, H, searching, scale, force) {
        const u = root.u;
        const S = root.hexSize * u * scale;
        const core = root.coreSize * u * Math.max(0.8, scale);
        // Márgenes: la barra puede estar en cualquiera de los 4 lados
        const bar = Theme.size.barHeight + 10, pos = Theme.barPosition, edge = 14;
        const box = { l: pos === "left" ? bar : edge, r: pos === "right" ? bar : edge,
                      t: (pos === "top" ? bar : edge) + (searching ? 80 * u : 0),
                      b: (pos === "bottom" ? bar : edge) + 70 * u };      // abajo: botón de estilo
        const R0 = core / 2 + S * 0.62 + 34 * u;
        let depth = 0;
        for (let k = 1; k < 4; k++) if (full[k].length > 0) depth = k;

        const n0 = full[0].length;
        const angle0 = i => -Math.PI / 2 + i * 2 * Math.PI / Math.max(1, n0);
        const sel0 = path.length > 0 ? path[0] : -1;

        // La rueda se corre al lado contrario de la rama abierta
        let cx = W / 2, cy = H / 2;
        if (depth > 0 && sel0 >= 0) {
            const h = angle0(sel0), dx = -Math.cos(h), dy = -Math.sin(h);
            const reach = R0 + S * 0.6;
            let t = 1e9;
            if (dx > 0.01) t = Math.min(t, (W - box.r - reach - cx) / dx);
            if (dx < -0.01) t = Math.min(t, (cx - box.l - reach) / -dx);
            if (dy > 0.01) t = Math.min(t, (H - box.b - reach - cy) / dy);
            if (dy < -0.01) t = Math.min(t, (cy - box.t - reach) / -dy);
            t = Math.max(0, Math.min(t, 700 * u));
            cx += dx * t;
            cy += dy * t;
        }

        const levels = [[], [], [], []];
        const sizes = [S, S, S, S];
        const hubs = [null, null, null, null];
        const discs = [{ x: cx, y: cy, r: core / 2 + 6 }];    // hexágonos ya puestos
        const segs = [];                                        // líneas ya puestas

        for (let i = 0; i < n0; i++) {
            const a = angle0(i);
            const p = { x: cx + R0 * Math.cos(a), y: cy + R0 * Math.sin(a) };
            levels[0].push(p);
            discs.push({ x: p.x, y: p.y, r: S * 0.57 });
        }
        if (sel0 >= 0 && levels[0][sel0])
            segs.push([cx, cy, levels[0][sel0].x, levels[0][sel0].y]);

        let from = { x: cx, y: cy };
        for (let k = 1; k <= depth; k++) {
            const P = levels[k - 1][path[k - 1]];
            if (!P) break;
            // Prueba varias direcciones (hacia afuera primero) y se queda con la que
            // muestra todo más grande, más separado y más cerca de su padre
            const key = [W, H, Theme.barPosition, searching, scale, force, k < depth, k,
                         full.slice(0, k + 1).map(l => l.map(it => it.key ?? (it.type + ":" + it.name)).join("|")).join("/"),
                         path.slice(0, k).join(",")].join("#");
            const pick = root.remember(key, () => {
                const back = Math.atan2(from.y - P.y, from.x - P.x);
                let best = null, bestScore = -1e18;
                for (const turn of [0, 0.55, -0.55, 1.1, -1.1]) {
                    const aim = back + Math.PI + turn;
                    const h = { x: P.x + Math.cos(aim) * sizes[k - 1] * 1.12, y: P.y + Math.sin(aim) * sizes[k - 1] * 1.12 };
                    if (discs.some(c => Math.hypot(c.x - h.x, c.y - h.y) < c.r + 6)) continue;
                    const trial = root.cluster(full[k].length, h, aim, S, discs, segs.concat([[P.x, P.y, h.x, h.y]]),
                                               W, H, box, force, P, k < depth);
                    if (!trial) continue;
                    let spread = 0;
                    for (const it of trial.items) spread += Math.hypot(it.x - h.x, it.y - h.y);
                    const score = trial.items.length * 1000 + trial.size * 20 + trial.gap * 40
                        - spread / Math.max(1, trial.items.length) / S * 3 - Math.abs(turn) * 6;
                    if (score > bestScore) { bestScore = score; best = { got: trial, hub: h }; }
                    if (trial.size === S && trial.gap >= 1.55) break;      // ya es lo ideal
                }
                return best;
            });
            if (!pick) return null;
            const got = pick.got, hub = pick.hub;
            hubs[k] = hub;
            segs.push([P.x, P.y, hub.x, hub.y]);
            const placed = got.items;
            const Sk = got.size;
            levels[k] = placed;
            sizes[k] = Sk;
            placed.forEach((p, i) => {
                discs.push({ x: p.x, y: p.y, r: Sk * 0.57 });
                // la línea (curva) también es un obstáculo para lo que venga después
                let px = hub.x, py = hub.y;
                for (let t = 0.125; t <= 1.0001; t += 0.125) {
                    const u = 1 - t;
                    const x = u * u * hub.x + 2 * u * t * p.cx + t * t * p.x;
                    const y = u * u * hub.y + 2 * u * t * p.cy + t * t * p.y;
                    segs.push([px, py, x, y]);
                    px = x; py = y;
                }
            });
            from = hub;
        }

        return {
            center: Qt.point(cx, cy), size: S, sizes: sizes, core: core,
            levels: levels.map(l => l.map(p => Qt.point(p.x, p.y))),
            ctrls: levels.map(l => l.map(p => Qt.point(p.cx ?? p.x, p.cy ?? p.y))),
            hubs: hubs.map(h => h ? Qt.point(h.x, h.y) : Qt.point(cx, cy))
        };
    }

    // Constelación de «count» hexágonos alrededor de la estrella «hub», mirando hacia «dir».
    // Se reparten en arcos alrededor de su estrella, en una zona propia, apartada de las
    // demás ramas. Cada hijo tiene su propia línea desde la estrella; si en recto pasaría
    // por debajo de otro hexágono, se curva. Primero prueba separaciones amplias; si no
    // caben, achica solo esta rama. Devuelve { items, size } o null.
    function cluster(count, hub, dir, S0, discs, segs, W, H, box, force, owner, tight) {
        let partial = [], partialSize = S0;
        for (const shrink of [1, 0.88, 0.77, 0.68, 0.6]) {
            const S = S0 * shrink, rr = S * 0.5;
            // posiciones posibles: arcos alrededor de la estrella
            const cands = [];
            for (let j = 0; j < 9; j++) {
                const r = S * ((tight ? 1.35 : 1.6) + j * 1.05);
                const st = S * 0.55 / r;
                for (let m = -90; m <= 90; m++) {
                    const dev = m * st + (j % 2 ? st / 2 : 0);
                    if (Math.abs(dev) > 1.45) continue;
                    const x = hub.x + r * Math.cos(dir + dev), y = hub.y + r * Math.sin(dir + dev);
                    if (x - S * 0.45 < box.l || x + S * 0.45 > W - box.r || y - S * 0.52 < box.t || y + S * 0.52 > H - box.b) continue;
                    // zona propia: aire entre esta rama y lo demás, y más cerca de su
                    // padre que de cualquier otro hexágono (así se ve de dónde nace)
                    if (discs.some(c => Math.hypot(c.x - x, c.y - y) < c.r + rr + S * 0.35)) continue;
                    const mine0 = Math.hypot(owner.x - x, owner.y - y);
                    if (discs.some(c => (c.x !== owner.x || c.y !== owner.y) && c.r < S0
                                   && Math.hypot(c.x - x, c.y - y) < mine0 * 0.72)) continue;
                    if (segs.some(sg => root.segDist(sg[0], sg[1], sg[2], sg[3], x, y) < rr + 8)) continue;
                    cands.push({ x: x, y: y, dev: dev, score: r + Math.abs(dev) * r * 0.55 });
                }
            }
            cands.sort((a, b) => a.score - b.score);
            // Si debajo hay otra rama abierta, esta se recoge para dejarle espacio
            for (const f of (tight ? [1.3, 1.18] : [1.9, 1.6, 1.38, 1.2])) {
                const gap = S * f;
                const chosen = [], mine = [];
                // Primera pasada: líneas rectas o casi; segunda: curvas para los que falten
                for (const bend of [3, 13]) for (const c of cands) {
                    if (chosen.length >= count) break;
                    if (chosen.some(o => Math.hypot(o.x - c.x, o.y - c.y) < gap)) continue;
                    if (mine.some(sg => root.segDist(sg[0], sg[1], sg[2], sg[3], c.x, c.y) < rr + 4)) continue;
                    const path = root.route(hub, c, rr, discs, chosen, bend, W, H, box);
                    if (!path) continue;
                    chosen.push({ x: c.x, y: c.y, dev: c.dev, cx: path.cx, cy: path.cy });
                    for (let k = 1; k < path.pts.length; k++)
                        mine.push([path.pts[k - 1].x, path.pts[k - 1].y, path.pts[k].x, path.pts[k].y]);
                }
                if (chosen.length === count)
                    return { items: chosen.sort((a, b) => a.dev - b.dev), size: S, gap: f };
                if (chosen.length > partial.length) { partial = chosen; partialSize = S; }
            }
        }
        if (!force) return null;
        return { items: partial.sort((a, b) => a.dev - b.dev), size: partialSize, gap: 0 };
    }

    // Línea propia de la estrella a «c»: recta si está libre; si no, curva que rodea
    // los hexágonos. Devuelve el punto de control y los puntos del trazo (o null).
    function route(hub, c, rr, discs, chosen, bend, W, H, box) {
        const dx = c.x - hub.x, dy = c.y - hub.y, L = Math.hypot(dx, dy) || 1;
        const nx = -dy / L, ny = dx / L, mx = (hub.x + c.x) / 2, my = (hub.y + c.y) / 2;
        for (const k of [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6, -6].slice(0, bend)) {
            const cx = mx + nx * k * 0.15 * L, cy = my + ny * k * 0.15 * L;
            const pts = [{ x: hub.x, y: hub.y }];
            let ok = true;
            for (let t = 1 / 10; t < 1 && ok; t += 1 / 10) {
                const u = 1 - t;
                const x = u * u * hub.x + 2 * u * t * cx + t * t * c.x;
                const y = u * u * hub.y + 2 * u * t * cy + t * t * c.y;
                pts.push({ x: x, y: y });
                if (x < box.l - 6 || x > W - box.r + 6 || y < box.t - 6 || y > H - box.b + 6) { ok = false; break; }   // sin salirse
                if (Math.hypot(x - c.x, y - c.y) < rr * 1.05) continue;          // dentro de su propio hexágono
                if (discs.some(o => Math.hypot(o.x - x, o.y - y) < o.r * 0.95)) ok = false;
                else if (chosen.some(o => Math.hypot(o.x - x, o.y - y) < rr * 0.92)) ok = false;
            }
            if (ok) {
                pts.push({ x: c.x, y: c.y });
                return { cx: cx, cy: cy, pts: pts };
            }
        }
        return null;
    }

    // ---------- Color del centro: el del ícono señalado ----------
    onPointedItemChanged: if (!root.pointedItem) root.accent = Theme.primary

    Behavior on accent { ColorAnimation { duration: Theme.anim.normal } }

    // ---------- Apertura ----------
    Connections {
        target: Launcher
        function onShownChanged() {
            if (!Launcher.shown) return;
            root.query = "";
            root.lastMouse = Qt.point(-1000, -1000);
            root.memo = ({});
            root.reset();
            grid.reset();
            hive.reset();
            keys.forceActiveFocus();
        }
        // Al tocar un corazón cambian las favoritas: se sigue señalando lo mismo
        function onRootItemsChanged() {
            if (!Launcher.shown || root.query !== "") return;
            const item = root.path.length > 0 ? root.full[0][root.path[0]] : null;
            const at = item ? Launcher.rootItems.findIndex(i => i.key === item.key) : -1;
            if (item && at < 0) { root.reset(); return; }
            if (item) root.path = [at].concat(root.path.slice(1));
            root.rebuild();
        }
        function onSubfoldersChanged() { if (Launcher.shown) root.rebuild(); }
    }

    // ---------- Teclado ----------
    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            event.accepted = true;
            if (event.key === Qt.Key_Tab) {
                Launcher.setStyle(Launcher.style === "rings" ? "grid" : Launcher.style === "grid" ? "wheel" : "rings");
                return;
            }
            if (Launcher.style === "rings") {
                hive.handleKey(event);
                return;
            }
            if (Launcher.style === "grid") {
                grid.handleKey(event);
                return;
            }
            const key = event.key;
            const level = Math.max(0, root.path.length - 1);
            const count = root.shownCount(level);
            if (key === Qt.Key_Escape) {
                if (root.query !== "") { root.query = ""; root.reset(); }
                else if (root.path.length > 0) root.reset();
                else Launcher.close();
            } else if ((key === Qt.Key_Right || key === Qt.Key_Left) && count > 0) {
                root.step(level, key === Qt.Key_Right ? 1 : -1);
            } else if (key === Qt.Key_Up) {
                if (root.path.length === 0) { if (count > 0) root.point(0, 0); }
                else if (level < 3 && root.full[level + 1].length > 0)
                    root.point(level + 1, Math.floor((root.full[level + 1].length - 1) / 2));
            } else if (key === Qt.Key_Down) {
                if (root.path.length > 0) { root.path = root.path.slice(0, -1); root.rebuild(); }
            } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
                if (root.path.length > 0) root.activate(level, root.path[level]);
            } else if (key === Qt.Key_Backspace) {
                root.query = root.query.slice(0, -1);
                root.reset();
            } else if (event.text.length === 1 && event.text >= " " && (root.query !== "" || event.text !== " ")
                       && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                root.query += event.text;
                root.reset();
            }
            event.accepted = true;
        }
    }

    // Lee el color dominante del ícono señalado (fuera de la vista)
    Canvas {
        id: sampler
        x: -100
        width: 24
        height: 24

        readonly property string url: {
            const levels = [level0, level1, level2, level3];
            const d = root.path.length - 1;
            return d >= 0 && levels[d].currentNode ? String(levels[d].currentNode.iconImage.source) : "";
        }

        // La primera vez el ícono se carga aparte y se pinta al llegar
        function refresh() {
            if (url === "") return;
            if (isImageLoaded(url)) requestPaint();
            else loadImage(url);
        }

        onUrlChanged: refresh()
        onImageLoaded: requestPaint()
        onAvailableChanged: refresh()
        onPaint: {
            if (url === "" || !isImageLoaded(url)) return;
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, 24, 24);
            ctx.drawImage(url, 0, 0, 24, 24);
            const px = ctx.getImageData(0, 0, 24, 24).data;
            let r = 0, g = 0, b = 0, total = 0;
            for (let i = 0; i < px.length; i += 4) {
                const hi = Math.max(px[i], px[i + 1], px[i + 2]);
                const lo = Math.min(px[i], px[i + 1], px[i + 2]);
                // Pesan más los puntos con color que los grises
                const w = px[i + 3] > 128 && hi > 60 ? (hi - lo) * (hi - lo) / 65025 : 0;
                r += px[i] * w; g += px[i + 1] * w; b += px[i + 2] * w; total += w;
            }
            if (total < 1) { root.accent = Theme.primary; return; }
            const c = Qt.rgba(r / total / 255, g / total / 255, b / total / 255, 1);
            // Que nunca quede demasiado oscuro sobre el velo
            root.accent = c.hslLightness < 0.55 ? Qt.hsla(c.hslHue, c.hslSaturation, 0.6, 1) : c;
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: Launcher.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }

        // ---------- Velo ----------
        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.background, 0.68)
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Launcher.close()
            onWheel: wheel => {
                if (Launcher.style === "rings") hive.turn(wheel.angleDelta.y);
                else if (Launcher.style === "grid") grid.scroll(wheel.angleDelta.y < 0 ? 1 : -1);
                else root.turn(Math.max(0, root.path.length - 1), wheel.angleDelta.y);
            }
        }

        // ---------- Búsqueda: solo aparece al escribir ----------
        Rectangle {
            visible: opacity > 0
            opacity: root.query !== "" && Launcher.style === "wheel" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim.fast } }
            anchors.horizontalCenter: parent.horizontalCenter
            y: (Theme.barPosition === "top" ? Theme.size.barHeight : 0) + 20 * root.u
            width: 460 * root.u
            height: 56 * root.u
            radius: height / 2
            color: Theme.alpha(Theme.shadow, 0.22)

            RyuText {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.height * 0.5
                width: parent.width - parent.height
                elide: Text.ElideLeft
                text: "→   " + root.query
                size: Math.max(13, Math.round(24 * root.u))
                color: Theme.alpha(Theme.clockText, 0.8)
            }
        }

        // ---------- Anillos ----------
        LauncherHive {
            id: hive
            anchors.fill: parent
            u: root.u
            visible: opacity > 0
            opacity: Launcher.style === "rings" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }
        }

        // ---------- Cuadrícula ----------
        LauncherGrid {
            id: grid
            anchors.fill: parent
            u: root.u
            visible: opacity > 0
            opacity: Launcher.style === "grid" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }
        }

        // ---------- Botón para cambiar de estilo ----------
        Rectangle {
            id: switcher
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - 36 * root.u - (Theme.barPosition === "bottom" ? Theme.size.barHeight : 0)
            width: 156 * root.u
            height: 44 * root.u
            radius: height / 2
            color: Theme.alpha(Theme.shadow, 0.18)
            z: 10

            Row {
                anchors.centerIn: parent
                spacing: 14 * root.u

                Repeater {
                    model: ["rings", "grid", "wheel"]

                    LauncherIcon {
                        id: option
                        required property string modelData
                        width: 30 * root.u
                        height: width
                        style: option.modelData
                        color: Theme.clockText
                        opacity: Launcher.style === option.modelData ? 1 : 0.35

                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            onClicked: Launcher.setStyle(option.modelData)
                        }
                    }
                }
            }
        }

        Item {
            id: sky
            anchors.fill: parent
            visible: opacity > 0
            opacity: Launcher.style === "wheel" ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }

            property point middle: root.layout.center
            Behavior on middle { PropertyAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }

            // ---------- Centro ----------
            Rectangle {
                x: sky.middle.x - width / 2
                y: sky.middle.y - height / 2
                width: root.layout.core
                Behavior on width { NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }
                height: width
                radius: width / 2
                color: "transparent"
                border.color: root.accent
                border.width: Math.max(2, 5 * root.u)
                opacity: 0.9
            }

            Image {
                x: sky.middle.x - width / 2
                y: sky.middle.y - height / 2
                width: root.layout.core * 0.79
                Behavior on width { NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }
                height: width
                source: "file://" + Quickshell.shellDir + "/assets/logo/ryu-logo.png"
                fillMode: Image.PreserveAspectFit
                mipmap: true
            }

            RyuText {
                visible: root.query !== "" && root.full[0].length === 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: sky.middle.y + root.layout.core * 0.62
                text: "Sin resultados"
                size: Math.max(13, Math.round(24 * root.u))
                color: Theme.clockText
            }

            // Todas las líneas van aquí, debajo de los hexágonos
            Item {
                id: lines
                anchors.fill: parent
            }

            LauncherLevel {
                id: level0
                anchors.fill: parent
                lineLayer: lines
                items: root.full[0].slice(0, root.shownCount(0))
                points: root.layout.levels[0]
                ctrls: root.layout.ctrls[0]
                size: root.layout.sizes[0]
                compact: root.layout.sizes[0] < 100
                center: sky.middle
                fromCenter: true
                inner: root.layout.core / 2
                current: root.shownIndex(0)
                accent: root.accent
                onPointed: (index, at) => root.hover(0, index, at)
                onClicked: index => root.activate(0, index)
                onWheeled: direction => root.turn(0, -120 * direction)
            }

            LauncherLevel {
                id: level1
                anchors.fill: parent
                lineLayer: lines
                items: root.full[1].slice(0, root.shownCount(1))
                points: root.layout.levels[1]
                ctrls: root.layout.ctrls[1]
                size: root.layout.sizes[1]
                compact: root.layout.sizes[1] < 100
                center: sky.middle
                hub: root.layout.hubs[1] || Qt.point(0, 0)
                origin: level0.currentSpot
                originSize: level0.size
                current: root.shownIndex(1)
                accent: root.accent
                onPointed: (index, at) => root.hover(1, index, at)
                onClicked: index => root.activate(1, index)
                onWheeled: direction => root.turn(1, -120 * direction)
            }

            LauncherLevel {
                id: level2
                anchors.fill: parent
                lineLayer: lines
                items: root.full[2].slice(0, root.shownCount(2))
                points: root.layout.levels[2]
                ctrls: root.layout.ctrls[2]
                size: root.layout.sizes[2]
                compact: root.layout.sizes[2] < 100
                center: sky.middle
                hub: root.layout.hubs[2] || Qt.point(0, 0)
                origin: level1.currentSpot
                originSize: level1.size
                current: root.shownIndex(2)
                accent: root.accent
                onPointed: (index, at) => root.hover(2, index, at)
                onClicked: index => root.activate(2, index)
                onWheeled: direction => root.turn(2, -120 * direction)
            }

            LauncherLevel {
                id: level3
                anchors.fill: parent
                lineLayer: lines
                items: root.full[3].slice(0, root.shownCount(3))
                points: root.layout.levels[3]
                ctrls: root.layout.ctrls[3]
                size: root.layout.sizes[3]
                compact: root.layout.sizes[3] < 100
                center: sky.middle
                hub: root.layout.hubs[3] || Qt.point(0, 0)
                origin: level2.currentSpot
                originSize: level2.size
                current: root.shownIndex(3)
                accent: root.accent
                onPointed: (index, at) => root.hover(3, index, at)
                onClicked: index => root.activate(3, index)
                onWheeled: direction => root.turn(3, -120 * direction)
            }
        }
    }
}
