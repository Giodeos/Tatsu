pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Contenido del overview (bolsa del Ryūketsu)
//  10 escritorios en 2 filas pegadas, con el mapa de sus
//  ventanas (solo íconos), y una fila para las minimizadas.
//  Flechas: moverse · Enter o clic: traer al frente
//  1 a 0: mandar la ventana a ese escritorio · M: minimizar
//  Arrastrar una ventana a otro escritorio la cambia de lugar;
//  soltarla en la fila de minimizadas la minimiza.
//  Esc: cerrar
// ============================================================

Item {
    id: page

    // Los pasa Ryuketsu: unidad proporcional a la pantalla y ancho
    property real unit: 1
    property real contentW: 900

    // Unidad reducida: todo el contenido a escala
    readonly property real u: page.unit * 0.83

    readonly property real gap: 6 * page.u
    readonly property real tileW: (page.contentW - 4 * page.gap) / 5
    readonly property real tileH: page.tileW * 9 / 16
    readonly property real slotSize: 44 * page.u
    readonly property real pad: 7 * page.u
    readonly property real tgap: 5 * page.u

    implicitWidth: page.contentW
    implicitHeight: col.implicitHeight

    // ---------- Selección ----------
    property string selectedId: ""
    readonly property int currentDesk: Overview.windows.length > 0 ? Overview.windows[0].cur : 1

    readonly property var items: {
        const r = [];
        for (let n = 1; n <= 10; n++) {
            for (const w of Overview.onDesktop(n)) r.push(w);
        }
        for (const w of Overview.minimized()) r.push(w);
        return r;
    }
    readonly property int selectedIndex: page.items.findIndex(w => w.id === page.selectedId)
    readonly property var selectedWindow: page.selectedIndex >= 0 ? page.items[page.selectedIndex] : null

    function step(d) {
        const n = page.items.length;
        if (n === 0) return;
        const i = page.selectedIndex < 0 ? 0 : (page.selectedIndex + d + n) % n;
        page.selectedId = page.items[i].id;
    }

    function activate() {
        if (!page.selectedWindow) {
            Overview.close();
            return;
        }
        Overview.act("activate", page.selectedId, 0);
        Overview.close();
    }

    function iconFor(app) {
        const e = DesktopEntries.heuristicLookup(app);
        const name = e ? e.icon : app.toLowerCase();
        return Quickshell.iconPath(name, true) || Quickshell.iconPath("application-x-executable");
    }

    // ---------- Arrastrar con el mouse ----------
    property var dragWin: null
    property bool dragging: false
    property real dragX: 0
    property real dragY: 0
    property real pressX: 0
    property real pressY: 0
    property int hoverDesk: 0
    property bool hoverShelf: false

    // Escritorio (1 a 10) bajo un punto de la página, o 0
    function deskAt(px, py) {
        const q = deskGrid.mapFromItem(page, px, py);
        if (q.x < 0 || q.y < 0 || q.x > deskGrid.width || q.y > deskGrid.height) return 0;
        const cw = page.tileW + page.gap;
        const ch = page.tileH + page.gap;
        const c = Math.floor(q.x / cw);
        const r = Math.floor(q.y / ch);
        if (c < 0 || c > 4 || r < 0 || r > 1) return 0;
        if (q.x - c * cw > page.tileW || q.y - r * ch > page.tileH) return 0;
        return r * 5 + c + 1;
    }

    function overShelf(px, py) {
        const q = shelfZone.mapFromItem(page, px, py);
        return q.x >= 0 && q.x <= shelfZone.width && q.y >= -8 * page.u && q.y <= shelfZone.height + 8 * page.u;
    }

    function dragCancel() {
        page.dragWin = null;
        page.dragging = false;
        page.hoverDesk = 0;
        page.hoverShelf = false;
    }

    function dragStart(w, p) {
        page.dragWin = w;
        page.pressX = p.x;
        page.pressY = p.y;
        page.dragging = false;
    }

    function dragMove(p) {
        if (!page.dragWin) return;
        if (!page.dragging && Math.hypot(p.x - page.pressX, p.y - page.pressY) > 8 * page.u)
            page.dragging = true;
        if (page.dragging) {
            page.dragX = p.x;
            page.dragY = p.y;
            page.hoverDesk = page.deskAt(p.x, p.y);
            page.hoverShelf = page.hoverDesk === 0 && page.overShelf(p.x, p.y);
        }
    }

    function dragEnd(p) {
        const w = page.dragWin;
        const was = page.dragging;
        page.dragWin = null;
        page.dragging = false;
        page.hoverDesk = 0;
        page.hoverShelf = false;
        if (!w) return;
        if (!was) {
            page.selectedId = w.id;
            page.activate();
            return;
        }
        const d = page.deskAt(p.x, p.y);
        if (d > 0) {
            if (d !== w.esc || w.min) Overview.act("move", w.id, d);
        } else if (page.overShelf(p.x, p.y) && !w.min) {
            Overview.act("minimize", w.id, 0);
        }
    }

    Connections {
        target: Overview
        function onShownChanged() {
            page.dragCancel();
            if (Overview.shown) {
                const aqui = Overview.onDesktop(page.currentDesk);
                const activa = aqui.find(w => w.act);
                page.selectedId = activa ? activa.id : (aqui.length > 0 ? aqui[0].id : "");
                focusTimer.restart();
            }
        }
    }

    // El foco se pide un momento después, cuando la bolsa ya es visible
    Timer {
        id: focusTimer
        interval: 60
        onTriggered: keys.forceActiveFocus()
    }

    // ---------- Teclado ----------
    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            const k = event.key;
            if (k === Qt.Key_Escape)
                Overview.close();
            else if (k === Qt.Key_Left || k === Qt.Key_Up)
                page.step(-1);
            else if (k === Qt.Key_Right || k === Qt.Key_Down)
                page.step(1);
            else if (k === Qt.Key_Return || k === Qt.Key_Enter)
                page.activate();
            else if (k === Qt.Key_M && page.selectedWindow)
                Overview.act("minimize", page.selectedId, 0);
            else if (k >= Qt.Key_0 && k <= Qt.Key_9 && page.selectedWindow)
                Overview.act("move", page.selectedId, k === Qt.Key_0 ? 10 : k - Qt.Key_0);
        }
    }

    // ---------- Contenido ----------
    Column {
        id: col
        width: page.contentW
        spacing: page.gap

        RyuText {
            text: "Escritorios"
            color: Theme.surfaceVariantText
            size: 14 * page.u
            leftPadding: 6 * page.u
            opacity: 0.9
        }

        // Escritorios 1 a 10, en 2 filas pegadas
        Grid {
            id: deskGrid
            columns: 5
            spacing: page.gap

            Repeater {
                model: 10

                Rectangle {
                    id: tile
                    required property int index
                    readonly property var wins: Overview.onDesktop(tile.index + 1)
                    readonly property bool target: page.hoverDesk === tile.index + 1
                    readonly property bool here: page.selectedId === "" && page.currentDesk === tile.index + 1
                    readonly property var rects: {
                        const n = tile.wins.length;
                        const L = tile.wins.map(w => ({ x: w.x / w.pan, y: w.y / w.pal, w: w.an / w.pan, h: w.al / w.pal }));
                        if (n === 1) return [{ x: 0, y: 0, w: 1, h: 1 }];
                        let bad = false;
                        for (let i = 0; i < n; i++) {
                            for (let j = i + 1; j < n; j++) {
                                const ox = Math.min(L[i].x + L[i].w, L[j].x + L[j].w) - Math.max(L[i].x, L[j].x);
                                const oy = Math.min(L[i].y + L[i].h, L[j].y + L[j].h) - Math.max(L[i].y, L[j].y);
                                if (ox > 0.05 && oy > 0.05) bad = true;
                            }
                        }
                        if (!bad) {
                            const x0 = Math.min(...L.map(a => a.x));
                            const y0 = Math.min(...L.map(a => a.y));
                            const x1 = Math.max(...L.map(a => a.x + a.w));
                            const y1 = Math.max(...L.map(a => a.y + a.h));
                            const bw = (x1 - x0) || 1;
                            const bh = (y1 - y0) || 1;
                            return L.map(a => ({ x: (a.x - x0) / bw, y: (a.y - y0) / bh, w: a.w / bw, h: a.h / bh }));
                        }
                        const r = [{ x: 0, y: 0, w: 0.5, h: 1 }];
                        for (let k = 1; k < n; k++) r.push({ x: 0.5, y: (k - 1) / (n - 1), w: 0.5, h: 1 / (n - 1) });
                        return r;
                    }
                    function rect(i) { return tile.rects[i] ?? ({ x: 0, y: 0, w: 0, h: 0 }); }

                    width: page.tileW
                    height: page.tileH
                    radius: Theme.radius.md * page.u
                    color: tile.target ? Theme.alpha(Theme.secondaryContainer, 0.6) : Theme.alpha(Theme.surfaceContainerLow, 0.9)
                    border.width: tile.target || tile.here ? 2 : 1
                    border.color: tile.target ? Theme.secondary : tile.here ? Theme.primary : Theme.outlineVariant

                    Repeater {
                        model: tile.wins

                        Rectangle {
                            id: win
                            required property int index
                            required property var modelData
                            readonly property bool sel: win.modelData.id === page.selectedId
                            readonly property bool lifted: page.dragging && page.dragWin !== null && page.dragWin.id === win.modelData.id

                            x: page.pad + tile.rect(win.index).x * (tile.width - 2 * page.pad) + page.tgap / 2
                            y: page.pad + tile.rect(win.index).y * (tile.height - 2 * page.pad) + page.tgap / 2
                            width: tile.rect(win.index).w * (tile.width - 2 * page.pad) - page.tgap
                            height: tile.rect(win.index).h * (tile.height - 2 * page.pad) - page.tgap
                            radius: 4 * page.u
                            opacity: win.lifted ? 0.35 : 1
                            color: win.sel ? Theme.alpha(Theme.primary, 0.25) : Theme.alpha(Theme.surfaceContainerHighest, 0.9)
                            border.width: win.sel ? 2 : 1
                            border.color: win.sel ? Theme.primary : Theme.outline

                            IconImage {
                                anchors.centerIn: parent
                                width: Math.max(12, Math.min(win.width, win.height) * 0.55)
                                height: width
                                source: page.iconFor(win.modelData.app)
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onEntered: if (!page.dragging) page.selectedId = win.modelData.id
                                onPressed: mouse => page.dragStart(win.modelData, mapToItem(page, mouse.x, mouse.y))
                                onPositionChanged: mouse => {
                                    if (pressed) page.dragMove(mapToItem(page, mouse.x, mouse.y));
                                }
                                onReleased: mouse => page.dragEnd(mapToItem(page, mouse.x, mouse.y))
                                onCanceled: page.dragCancel()
                            }
                        }
                    }

                    // Número del escritorio: pastilla separada de la esquina, sobre las ventanas
                    Rectangle {
                        z: 5
                        x: 8 * page.u
                        y: 8 * page.u
                        width: 20 * page.u
                        height: width
                        radius: width / 2
                        color: Theme.alpha(Theme.surfaceContainerHighest, 0.92)

                        RyuText {
                            anchors.centerIn: parent
                            text: tile.index + 1
                            color: Theme.surfaceText
                            size: 11 * page.u
                        }
                    }
                }
            }
        }

        // Nombre de la ventana seleccionada
        RyuText {
            width: parent.width
            height: 22 * page.u
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: page.selectedWindow ? page.selectedWindow.titulo : ""
            color: Theme.surfaceText
            size: 15 * page.u
        }

        RyuText {
            text: "Minimizadas"
            color: Theme.surfaceVariantText
            size: 14 * page.u
            leftPadding: 6 * page.u
            opacity: 0.9
        }

        // Fila de minimizadas: casillas pequeñas
        Item {
            id: shelfZone
            width: parent.width
            height: page.slotSize

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.md * page.u
                color: page.hoverShelf ? Theme.alpha(Theme.secondaryContainer, 0.6) : (page.dragging ? Theme.alpha(Theme.surfaceContainerLow, 0.5) : "transparent")
                border.width: page.hoverShelf ? 2 : (page.dragging ? 1 : 0)
                border.color: page.hoverShelf ? Theme.secondary : Theme.outlineVariant
            }

            Row {
                spacing: page.gap

                Repeater {
                    model: 10

                    Rectangle {
                        id: slot
                        required property int index
                        readonly property var win: Overview.minimized()[slot.index] ?? null
                        readonly property bool sel: slot.win !== null && slot.win.id === page.selectedId
                        readonly property bool lifted: slot.win !== null && page.dragging && page.dragWin !== null && page.dragWin.id === slot.win.id

                        width: page.slotSize
                        height: page.slotSize
                        radius: Theme.radius.md * page.u
                        opacity: slot.lifted ? 0.35 : 1
                        color: slot.win ? Theme.alpha(Theme.surfaceContainerHigh, 0.92) : "transparent"
                        border.width: slot.win ? (slot.sel ? 2 : 1) : 0
                        border.color: slot.sel ? Theme.primary : Theme.outlineVariant

                        IconImage {
                            visible: slot.win !== null
                            anchors.centerIn: parent
                            width: parent.height * 0.62
                            height: width
                            source: slot.win ? page.iconFor(slot.win.app) : ""
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: slot.win !== null
                            hoverEnabled: true
                            onEntered: if (!page.dragging) page.selectedId = slot.win.id
                            onPressed: mouse => page.dragStart(slot.win, mapToItem(page, mouse.x, mouse.y))
                            onPositionChanged: mouse => {
                                if (pressed) page.dragMove(mapToItem(page, mouse.x, mouse.y));
                            }
                            onReleased: mouse => page.dragEnd(mapToItem(page, mouse.x, mouse.y))
                                onCanceled: page.dragCancel()
                        }
                    }
                }
            }
        }
    }

    // Ícono que acompaña al mouse mientras se arrastra
    IconImage {
        z: 100
        visible: page.dragging && page.dragWin !== null
        width: 40 * page.u
        height: width
        x: page.dragX - width / 2
        y: page.dragY - height / 2
        source: page.dragWin ? page.iconFor(page.dragWin.app) : ""
    }
}
