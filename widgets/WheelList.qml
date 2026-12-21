import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Lista con scroll de controles dentro del hexágono (Ryu 4.20k).
// Tipos de fila: title, switch, choice (botones pequeños) y slider.
// Cada fila lleva: t (tipo), label, key ("dock.show") y prop (propiedad de
// SettingsPanel que da el valor). Todo se guarda y aplica al instante.
Item {
    id: root

    property real unit: 1
    property bool active: false
    property var items: []
    property int cur: 0
    property var pend: ({})        // valores de deslizadores aún sin guardar
    property var dirty: ({})
    property bool byMouse: false   // el cambio de fila vino del ratón (no desplazar)

    readonly property real pad: 70 * unit

    // ---------- Valores ----------
    function fmt(it, v) { return it.decimals !== undefined ? Number(v).toFixed(it.decimals) : String(Math.round(v)); }
    function snap(it, v) {
        const s = it.step !== undefined ? it.step : 1;
        const r = Math.round((v - it.from) / s) * s + it.from;
        return Number(Math.max(it.from, Math.min(it.to, r)).toFixed(3));
    }
    function val(it) { return it.get !== undefined ? it.get() : SettingsPanel[it.prop]; }
    function optsOf(it) { return typeof it.opts === "function" ? it.opts() : it.opts; }
    function shown(it) {
        const p = root.pend[it.key];
        return p !== undefined ? p : root.val(it);
    }
    function rowHeight(it) {
        if (it.t === "title") return 26 * unit;
        if (it.t === "switch") return 46 * unit;
        if (it.t === "choice") return 76 * unit;
        return 66 * unit;
    }
    function isNav(i) { return items[i] !== undefined && items[i].t !== "title"; }
    function firstNav() {
        for (let i = 0; i < items.length; i++) if (isNav(i)) return i;
        return 0;
    }

    // ---------- Acciones ----------
    function toggle(it) { SettingsPanel.live(it.key, !val(it)); }
    function stepChoice(it, d, wrap) {
        const o = optsOf(it);
        const n = o.length;
        if (n === 0) return;
        let i = 0;
        for (let k = 0; k < n; k++) if (o[k].id === val(it)) i = k;
        i += d;
        i = wrap ? (i + n) % n : Math.max(0, Math.min(n - 1, i));
        SettingsPanel.live(it.key, o[i].id);
    }
    function setPend(it, v) {
        const p = Object.assign({}, pend);
        p[it.key] = v;
        pend = p;
        const d = Object.assign({}, dirty);
        d[it.key] = v;
        dirty = d;
    }
    function stepSlider(it, d) {
        const s = it.step !== undefined ? it.step : 1;
        setPend(it, root.snap(it, shown(it) + d * s));
        commitTimer.restart();
    }
    function commit() {
        commitTimer.stop();
        const p = dirty;
        dirty = ({});
        for (const k in p) SettingsPanel.live(k, p[k]);
        settleTimer.restart();
    }
    Timer { id: commitTimer; interval: 400; onTriggered: root.commit() }
    Timer { id: settleTimer; interval: 1200; onTriggered: { if (!commitTimer.running) root.pend = ({}); } }

    // ---------- Teclado y scroll (los llama la rueda) ----------
    function move(d) {
        let i = cur + d;
        while (i >= 0 && i < items.length && !isNav(i)) i += d;
        if (i >= 0 && i < items.length) cur = i;
    }
    function moveH(d) {
        const it = items[cur];
        if (!it) return;
        if (it.t === "slider") stepSlider(it, d);
        else if (it.t === "choice") stepChoice(it, d, false);
    }
    function activate() {
        const it = items[cur];
        if (!it) return;
        if (it.t === "switch") toggle(it);
        else if (it.t === "choice") stepChoice(it, 1, true);
    }
    function maxY() { return Math.max(0, flick.contentHeight - flick.height); }
    function scrollBy(dy) { flick.contentY = Math.max(0, Math.min(maxY(), flick.contentY + dy)); }
    function reveal() {
        const it = rep.itemAt(cur);
        if (!it) return;
        const top = it.y + col.y;
        const bottom = top + it.height;
        if (top - 50 * unit < flick.contentY) flick.contentY = Math.max(0, top - 50 * unit);
        else if (bottom + 50 * unit > flick.contentY + flick.height) flick.contentY = Math.min(maxY(), bottom - flick.height + 50 * unit);
    }
    property real lastX: -1000
    property real lastY: -1000
    function hoverRow(i, pt) {
        if (pt) {
            if (Math.abs(pt.x - lastX) + Math.abs(pt.y - lastY) < 4) return;
            lastX = pt.x;
            lastY = pt.y;
        }
        if (cur !== i) {
            byMouse = true;
            cur = i;
        }
    }
    onCurChanged: {
        if (byMouse) byMouse = false;
        else reveal();
    }
    onActiveChanged: {
        if (active) {
            pend = ({});
            cur = firstNav();
            flick.contentY = 0;
        }
    }

    // ---------- Vista ----------
    Flickable {
        id: flick
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width * 0.9
        height: parent.height
        clip: true
        interactive: false
        contentWidth: width
        contentHeight: col.height + 2 * root.pad
        Behavior on contentY { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Column {
            id: col
            x: (flick.width - width) / 2
            y: flick.height > col.height + 2 * root.pad ? (flick.height - col.height) / 2 : root.pad
            width: flick.width * 0.96
            spacing: 6 * root.unit

            Repeater {
                id: rep
                model: root.items

                Item {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var it: row.modelData
                    readonly property bool sel: root.cur === row.index && row.it.t !== "title"

                    width: col.width
                    height: root.rowHeight(row.it)

                    // Se desvanece cerca del borde superior e inferior de la lista
                    opacity: {
                        const e = 70 * root.unit;
                        const c = row.y + col.y - flick.contentY + row.height / 2;
                        const slackTop = 0;
                        const slackBot = 0;
                        return Math.max(0, Math.min(1, Math.min((c + slackTop) / e, (flick.height - c + slackBot) / e)));
                    }

                    // Fondo de la fila marcada
                    Rectangle {
                        anchors.fill: parent
                        visible: row.it.t !== "title"
                        radius: 12 * root.unit
                        color: Theme.alpha(Theme.primary, row.sel ? 0.2 : 0.06)
                        border.width: row.sel ? 1 : 0
                        border.color: Theme.alpha(Theme.primary, 0.6)
                    }

                    // ----- Título de grupo -----
                    RyuText {
                        visible: row.it.t === "title"
                        anchors.left: parent.left
                        anchors.leftMargin: 6 * root.unit
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 2 * root.unit
                        text: row.it.text !== undefined ? row.it.text : ""
                        size: Math.round(15 * root.unit)
                        color: Theme.surfaceVariantText
                    }

                    // ----- Interruptor -----
                    Item {
                        visible: row.it.t === "switch"
                        anchors.fill: parent

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onPositionChanged: mouse => root.hoverRow(row.index, mapToItem(null, mouse.x, mouse.y))
                            onClicked: root.toggle(row.it)
                        }
                        RyuText {
                            anchors.left: parent.left
                            anchors.leftMargin: 18 * root.unit
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.it.label !== undefined ? row.it.label : ""
                            size: Math.round(18 * root.unit)
                            color: Theme.surfaceText
                        }
                        RyuSwitch {
                            anchors.right: parent.right
                            anchors.rightMargin: 18 * root.unit
                            anchors.verticalCenter: parent.verticalCenter
                            scale: root.unit
                            transformOrigin: Item.Right
                            checked: row.it.t === "switch" ? root.val(row.it) === true : false
                            onToggled: root.toggle(row.it)
                        }
                    }

                    // ----- Selector (botones pequeños) -----
                    Item {
                        visible: row.it.t === "choice"
                        anchors.fill: parent

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onPositionChanged: mouse => root.hoverRow(row.index, mapToItem(null, mouse.x, mouse.y))
                        }
                        RyuText {
                            anchors.left: parent.left
                            anchors.leftMargin: 18 * root.unit
                            y: 8 * root.unit
                            text: row.it.label !== undefined ? row.it.label : ""
                            size: Math.round(17 * root.unit)
                            color: Theme.surfaceText
                        }
                        Row {
                            id: chips
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.margins: 8 * root.unit
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8 * root.unit
                            height: 34 * root.unit
                            spacing: 5 * root.unit

                            Repeater {
                                id: chipRep
                                model: row.it.t === "choice" ? root.optsOf(row.it) : []

                                Rectangle {
                                    id: chip
                                    required property var modelData
                                    readonly property bool on: root.val(row.it) === chip.modelData.id

                                    width: (chips.width - (chipRep.count - 1) * chips.spacing) / Math.max(1, chipRep.count)
                                    height: chips.height
                                    radius: 9 * root.unit
                                    color: chip.on ? Theme.primary : Theme.alpha(Theme.primary, 0.12)

                                    RyuText {
                                        anchors.centerIn: parent
                                        text: chip.modelData.label
                                        size: Math.round(15 * root.unit)
                                        color: chip.on ? Theme.primaryText : Theme.surfaceText
                                    }
                                    MouseArea {
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onPositionChanged: mouse => root.hoverRow(row.index, mapToItem(null, mouse.x, mouse.y))
                                        onClicked: SettingsPanel.live(row.it.key, chip.modelData.id)
                                    }
                                }
                            }
                        }
                    }

                    // ----- Deslizador -----
                    Item {
                        id: sliderBox
                        visible: row.it.t === "slider"
                        anchors.fill: parent
                        readonly property real cur_: row.it.t === "slider" ? root.shown(row.it) : 0
                        readonly property real frac: row.it.t === "slider" ? Math.max(0, Math.min(1, (cur_ - row.it.from) / (row.it.to - row.it.from))) : 0

                        RyuText {
                            anchors.left: parent.left
                            anchors.leftMargin: 18 * root.unit
                            y: 8 * root.unit
                            text: row.it.label !== undefined ? row.it.label : ""
                            size: Math.round(17 * root.unit)
                            color: Theme.surfaceText
                        }
                        RyuText {
                            anchors.right: parent.right
                            anchors.rightMargin: 18 * root.unit
                            y: 8 * root.unit
                            text: row.it.t === "slider" ? (row.it.zeroText !== undefined && Math.round(sliderBox.cur_) === 0 ? row.it.zeroText : root.fmt(row.it, sliderBox.cur_)) + (row.it.unit !== undefined ? row.it.unit : "") : ""
                            size: Math.round(17 * root.unit)
                            color: Theme.surfaceVariantText
                        }
                        Item {
                            id: bar
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 20 * root.unit
                            anchors.rightMargin: 20 * root.unit
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 10 * root.unit
                            height: 22 * root.unit

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 6 * root.unit
                                radius: height / 2
                                color: Theme.alpha(Theme.primary, 0.2)
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: bar.width * sliderBox.frac
                                height: 6 * root.unit
                                radius: height / 2
                                color: Theme.primary
                            }
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: bar.width * sliderBox.frac - width / 2
                                width: 16 * root.unit
                                height: width
                                radius: width / 2
                                color: Theme.primary
                            }
                            MouseArea {
                                anchors.fill: parent
                                anchors.topMargin: -8 * root.unit
                                anchors.bottomMargin: -8 * root.unit
                                cursorShape: Qt.PointingHandCursor

                                function setAt(mx) {
                                    const f = Math.max(0, Math.min(1, mx / width));
                                    const s = row.it.step !== undefined ? row.it.step : 1;
                                    root.setPend(row.it, root.snap(row.it, row.it.from + f * (row.it.to - row.it.from)));
                                }
                                onPressed: mouse => { root.cur = row.index; setAt(mouse.x); }
                                onPositionChanged: mouse => { if (pressed) setAt(mouse.x); }
                                onReleased: root.commit()
                            }
                        }
                    }
                }
            }
        }
    }
}
