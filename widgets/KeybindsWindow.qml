pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Visor y gestor de atajos (Super+K)
//  Panel central con filtros, buscador y lista agrupada. En la
//  lista va solo el atajo principal (el que lleva Super); las
//  alternativas se ven en el detalle. Aparece en el monitor del mouse.
//  Las teclas se dibujan con KeyCombo.qml.
//  Lista: escribir busca, ↑ ↓ mueven, ← → cambian de filtro,
//  Enter abre el detalle, Esc cierra (búsqueda > visor).
//  Detalle: solo teclado. ↑ ↓ pasan de atajo, Enter o Esc vuelven.
//  Gestor: «Nuevo atajo», y ✎ 🗑 en la fila seleccionada
//  (KeybindEditor.qml).
// ============================================================

PanelWindow {
    id: root

    screen: Quickshell.screens.find(s => s.name === Keybinds.screenName) ?? Quickshell.screens[0]

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Keybinds.shown || stage.opacity > 0

    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Keybinds.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Keybinds.shown && Theme.blurStrength > 0 ? blurArea : null
    Region {
        id: blurArea
        item: stage
    }

    readonly property real u: Math.min(root.width / 2560, root.height / 1440)

    // Medidas de la lista
    readonly property real keyMul: 1.35             // tamaño de las teclas
    readonly property real keyColumn: 500 * root.u   // ancho reservado a las teclas

    property string query: ""
    property string filter: ""          // grupo elegido ("" = Todo)
    property int current: -1            // posición en la lista (nunca un título)
    property bool detail: false         // detalle del atajo elegido
    // Para no seleccionar sin querer cuando la lista se mueve bajo el mouse quieto
    property point lastMouse: Qt.point(-1000, -1000)

    // ---------- Grupos del visor ----------
    // Separa los grupos combinados de keybinds.conf
    function groupName(r) {
        const g = r.group.toUpperCase();
        if (g.startsWith("RYU SHELL")) return r.kind === "ryu" ? "Tatsu" : "Sistema";
        if (g.startsWith("TECLADO EPOMAKER")) return "EPOMAKER";
        if (g.startsWith("CAPTURAS")) return /grab|record|video/i.test(r.func + " " + r.detail) ? "Grabación" : "Capturas";
        return g.charAt(0) + g.slice(1).toLowerCase();
    }

    // Nombre corto en los filtros
    function chipName(g) {
        return ({ "Aplicaciones": "Apps", "Grabación": "Grabar" })[g] ?? g;
    }

    readonly property var groups: {
        const seen = [];
        Keybinds.all.forEach(r => {
            const g = root.groupName(r);
            if (seen.indexOf(g) < 0) seen.push(g);
        });
            return seen;
    }

    // Cuántos atajos tiene cada grupo ("" = todos)
    readonly property var counts: {
        const c = { "": Keybinds.all.length };
        Keybinds.all.forEach(r => {
            const g = root.groupName(r);
            c[g] = (c[g] || 0) + 1;
        });
        return c;
    }

    readonly property var chips: [{ id: "", label: "Todo" }]
    .concat(root.groups.map(g => ({ id: g, label: root.chipName(g) })))

    // Lista plana: títulos de grupo y filas, filtradas por grupo y por texto
    readonly property var rows: {
        const words = Keybinds.norm(root.query.replace(/\+/g, " ")).split(/\s+/).filter(w => w !== "");
        const items = [];
        Keybinds.all.forEach((r, n) => {
            const g = root.groupName(r);
            if (root.filter !== "" && g !== root.filter) return;
            if (!words.every(w => r.search.indexOf(w) >= 0)) return;
            items.push({ row: Object.assign({}, r, { group: g }), order: root.groups.indexOf(g) * 10000 + n });
        });
        items.sort((a, b) => a.order - b.order);
        const out = [];
        let last = "";
        items.forEach(it => {
            if (it.row.group !== last) {
                out.push({ header: true, group: it.row.group });
                last = it.row.group;
            }
            out.push(it.row);
        });
        return out;
    }

    readonly property var picked: root.current >= 0 ? (root.rows[root.current] ?? null) : null

    // ---------- Atajo principal y alternativas ----------
    function mainKey(keys) {
        return keys.find(k => k.startsWith("Super")) ?? keys[0] ?? "";
    }

    function altKeys(keys) {
        const m = root.mainKey(keys);
        return keys.filter(k => k !== m);
    }

    function px(v) {
        return Math.max(11, Math.round(v * root.u));
    }

    // Primera letra en mayúscula
    function cap(s) {
        return s.length > 0 ? s.charAt(0).toUpperCase() + s.slice(1) : s;
    }

    // ---------- Selección ----------
    function firstRow() {
        return root.rows.findIndex(r => !r.header);
    }

    function move(dir) {
        const n = root.rows.length;
        let i = root.current;
        for (let k = 0; k < n; k++) {
            i += dir;
            if (i < 0 || i >= n) return;
            if (!root.rows[i].header) {
                root.current = i;
                return;
            }
        }
    }

    function jump(dir, count) {
        for (let k = 0; k < count; k++) {
            const before = root.current;
            root.move(dir);
            if (root.current === before) break;
        }
    }

    // Solo cuenta si el mouse de verdad se movió, y nunca con el detalle abierto
    function hover(index, at) {
        if (root.detail) return;
        if (root.lastMouse.x < -999) { root.lastMouse = at; return; }
        if (Math.abs(at.x - root.lastMouse.x) + Math.abs(at.y - root.lastMouse.y) < 3) return;
        root.lastMouse = at;
        if (root.current !== index) root.current = index;
    }

    function toTop() {
        root.detail = false;
        root.spot = 0;
        root.current = root.firstRow();
        list.positionViewAtBeginning();
    }

    function setQuery(text) {
        root.query = text;
        root.toTop();
    }

    function setFilter(id) {
        root.filter = id;
        root.toTop();
    }

    function stepFilter(dir) {
        const ids = root.chips.map(c => c.id);
        const at = ids.indexOf(root.filter);
        root.setFilter(ids[(at + dir + ids.length) % ids.length]);
    }

    // Lleva la lista a una proporción (0 = arriba, 1 = abajo)
    function scrollRatio(r) {
        const range = Math.max(0, list.contentHeight - list.height);
        list.contentY = list.originY + Math.max(0, Math.min(1, r)) * range;
    }

    onCurrentChanged: {
        if (root.current < 0 || editor.open) return;
        // si arriba hay un título de grupo, se muestra junto con la fila
        const above = root.current > 0 && root.rows[root.current - 1].header;
        list.positionViewAtIndex(above ? root.current - 1 : root.current, ListView.Contain);
    }

    // ---------- Textos de apoyo ----------
    function kindName(kind) {
        return ({
            kwin: "Acción de KWin", kde: "Acción de KDE", app: "Aplicación",
            ryu: "Acción de Tatsu", cmd: "Comando",
            hw: "Tecla del teclado", nota: "Otro programa"
        })[kind] ?? kind;
    }

    // ---------- Gestor ----------
    property var doomed: null           // atajo por eliminar (pide confirmación)
    property int spot: 0                // Tab: 0 lista, 1 ✎, 2 🗑, 3 «Nuevo atajo»
    property int sure: 1                // confirmación: 0 Cancelar, 1 Eliminar

    function stepSpot(dir) {
        const spots = root.picked && root.picked.editable === true ? [0, 3, 1, 2] : [0, 3];
        const i = Math.max(0, spots.indexOf(root.spot));
        root.spot = spots[(i + dir + spots.length) % spots.length];
    }

    function useSpot() {
        const at = root.spot;
        root.spot = 0;
        if (at === 3) root.edit(null);
        else if (root.picked && at === 1) root.edit(root.picked);
        else if (root.picked && at === 2) root.askDelete(root.picked);
    }

    function cancelDelete() {
        root.doomed = null;
        keys.forceActiveFocus();
    }

    // Mientras se captura una tecla, KWin no ejecuta sus atajos
    ShortcutInhibitor {
        window: root
        enabled: editor.capturing
    }

    // Deja la tarjeta completa a la vista cuando aparece o cambia de tamaño
    function pinTop() {
        if (!editor.open) return;
        list.forceLayout();
        list.contentY = list.originY;
    }

    function edit(entry) {
        root.detail = false;
        editor.start(entry);
        Qt.callLater(root.pinTop);
    }

    function askDelete(entry) {
        root.doomed = entry;
        root.sure = 1;
        confirm.forceActiveFocus();
    }

    function confirmDelete() {
        if (root.doomed && !Keybinds.busy) Keybinds.remove(root.doomed.n);
        root.doomed = null;
        keys.forceActiveFocus();
    }

    // Al guardar o eliminar, la lista se relee: se conserva la posición
    Connections {
        target: Keybinds
        function onAllChanged() {
            if (!Keybinds.shown) return;
            Qt.callLater(() => {
                if (root.current < 0 || root.current >= root.rows.length || root.rows[root.current].header)
                    root.current = root.firstRow();
            });
        }
    }

    // ---------- Apertura ----------
    Connections {
        target: Keybinds
        function onShownChanged() {
            editor.finish();
            root.doomed = null;
            if (!Keybinds.shown) return;
            root.query = "";
            root.filter = "";
            root.lastMouse = Qt.point(-1000, -1000);
            root.toTop();
            keys.forceActiveFocus();
        }
    }

    // ---------- Teclado ----------
    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            event.accepted = true;
            const key = event.key;

            // Con el detalle abierto: solo pasar de atajo o volver
            if (root.detail) {
                if (key === Qt.Key_Escape || key === Qt.Key_Return || key === Qt.Key_Enter) root.detail = false;
                else if (key === Qt.Key_Down) root.move(1);
                else if (key === Qt.Key_Up) root.move(-1);
                return;
            }

            // Tab recorre ✎, 🗑 y «Nuevo atajo»
            if (key === Qt.Key_Tab || key === Qt.Key_Backtab) {
                root.stepSpot(key === Qt.Key_Tab ? 1 : -1);
                return;
            }
            if (root.spot !== 0) {
                if (key === Qt.Key_Return || key === Qt.Key_Enter) {
                    if (!event.isAutoRepeat) root.useSpot();
                    return;
                }
                root.spot = 0;
                if (key === Qt.Key_Escape) return;
            }

            if (key === Qt.Key_Escape) {
                if (root.query !== "") root.setQuery("");
                else Keybinds.close();
            } else if (key === Qt.Key_Down) {
                root.move(1);
            } else if (key === Qt.Key_Up) {
                root.move(-1);
            } else if (key === Qt.Key_Right) {
                root.stepFilter(1);
            } else if (key === Qt.Key_Left) {
                root.stepFilter(-1);
            } else if (key === Qt.Key_PageDown) {
                root.jump(1, 6);
            } else if (key === Qt.Key_PageUp) {
                root.jump(-1, 6);
            } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
                if (root.picked) root.detail = true;
            } else if (key === Qt.Key_Backspace) {
                root.setQuery(root.query.slice(0, -1));
            } else if (event.text.length === 1 && event.text >= " " && (root.query !== "" || event.text !== " ")
                && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                root.setQuery(root.query + event.text);
                }
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: Keybinds.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.anim.normal } }

        // ---------- Velo ----------
        Rectangle {
            anchors.fill: parent
            color: Theme.alpha(Theme.background, 0.68)
        }

        MouseArea {
            anchors.fill: parent
            onClicked: if (!editor.open && root.doomed === null) Keybinds.close()
        }

        // ---------- Panel ----------
        Rectangle {
            id: panel
            anchors.centerIn: parent
            width: Math.min(1240 * root.u, parent.width - 80)
            height: Math.min((editor.open ? 1300 : 1000) * root.u, parent.height - 80)
            radius: 30 * root.u
            color: Theme.alpha(Theme.background, 0.9)
            border.width: 1
            border.color: Theme.alpha(Theme.clockText, 0.12)

            // Absorbe los clics para que no cierren el visor
            MouseArea { anchors.fill: parent }

            // ---------- Filtros y buscador ----------
            Column {
                id: top
                x: 36 * root.u
                y: 32 * root.u
                width: parent.width - 72 * root.u
                spacing: 18 * root.u

                // Filtros: siempre en una sola fila (si no caben, se achican)
                Item {
                    id: chipBox
                    width: parent.width
                    height: chipRow.height * chipRow.scale

                    Row {
                        id: chipRow
                        spacing: 8 * root.u
                        scale: Math.min(1, chipBox.width / Math.max(1, chipRow.width))
                        transformOrigin: Item.TopLeft

                        Repeater {
                            model: root.chips

                            delegate: Rectangle {
                                id: chip
                                required property var modelData
                                readonly property bool on: root.filter === chip.modelData.id

                                height: 40 * root.u
                                width: chipLabel.width + 26 * root.u
                                radius: height / 2
                                color: chip.on ? Theme.alpha(Theme.primary, 0.32) : Theme.alpha(Theme.clockText, 0.08)
                                border.width: 1
                                border.color: chip.on ? Theme.alpha(Theme.primary, 0.7) : Theme.alpha(Theme.clockText, 0.10)

                                Row {
                                    id: chipLabel
                                    anchors.centerIn: parent
                                    spacing: 5 * root.u

                                    RyuText {
                                        text: chip.modelData.label
                                        size: root.px(17)
                                        weight: chip.on ? 700 : 500
                                        color: Theme.clockText
                                    }

                                    RyuText {
                                        text: "(" + (root.counts[chip.modelData.id] ?? 0) + ")"
                                        size: root.px(17)
                                        color: Theme.alpha(Theme.clockText, 0.5)
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: if (!root.detail) root.setFilter(chip.modelData.id)
                                }
                            }
                        }
                    }
                }

                Item {
                width: parent.width
                height: searchBox.height

                KeybindButton {
                    id: newButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    u: root.u
                    height: searchBox.height
                    on: true
                    marked: root.spot === 3
                    label: "+ Nuevo atajo"
                    onClicked: root.edit(null)
                }

                Rectangle {
                    id: searchBox
                    width: parent.width - newButton.width - 14 * root.u
                    height: 60 * root.u
                    radius: height / 2
                    color: Theme.alpha(Theme.shadow, 0.22)

                    RyuText {
                        anchors.verticalCenter: parent.verticalCenter
                        x: parent.height * 0.5
                        width: parent.width - parent.height
                        elide: Text.ElideLeft
                        text: root.query !== "" ? root.query : "Escribe para buscar un atajo"
                        size: root.px(23)
                        color: Theme.alpha(Theme.clockText, root.query !== "" ? 0.9 : 0.45)
                    }
                }
                }
            }

            // ---------- Lista ----------
            ListView {
                id: list
                x: 36 * root.u
                y: top.y + top.height + 22 * root.u
                width: parent.width - 72 * root.u - 22 * root.u     // a la derecha queda el margen de la barra de scroll
                height: parent.height - y - 76 * root.u
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.rows

                // Hueco arriba de la lista para la tarjeta de crear y editar
                header: Item {
                    width: 1
                    height: editor.open ? editor.height + 16 * root.u : 0
                    onHeightChanged: Qt.callLater(root.pinTop)
                }

                delegate: Item {
                    id: del
                    required property var modelData
                    required property int index

                    readonly property bool sel: !del.modelData.header && del.index === root.current

                    width: ListView.view.width
                    height: del.modelData.header
                    ? 60 * root.u
                    : Math.max(100 * root.u, keysRow.height + 36 * root.u, info.height + 36 * root.u)

                    // Título de grupo
                    RyuText {
                        visible: del.modelData.header
                        anchors.left: parent.left
                        anchors.leftMargin: 22 * root.u
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10 * root.u
                        text: del.modelData.group.toUpperCase()
                        size: root.px(21)
                        weight: 700
                        color: Theme.primary
                    }

                    // Fila de atajo
                    Rectangle {
                        visible: !del.modelData.header
                        anchors.fill: parent
                        anchors.topMargin: 4 * root.u
                        anchors.bottomMargin: 4 * root.u
                        radius: 16 * root.u
                        color: del.sel ? Theme.alpha(Theme.primary, 0.16) : "transparent"
                        border.width: del.sel ? 1 : 0
                        border.color: Theme.alpha(Theme.primary, 0.55)

                        // Teclas: solo el atajo principal
                        KeyCombo {
                            id: keysRow
                            x: 24 * root.u
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !del.modelData.header && del.modelData.keys.length > 0
                            keys: del.modelData.header ? "" : root.mainKey(del.modelData.keys)
                            u: root.u
                            mul: root.keyMul
                            lit: del.sel
                        }

                        RyuText {
                            visible: !del.modelData.header && del.modelData.keys.length === 0
                            x: 24 * root.u
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Sin tecla"
                            size: root.px(20)
                            color: Theme.primary
                        }

                        // Separador entre teclas y texto
                        Rectangle {
                            x: root.keyColumn
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1
                            height: parent.height * 0.5
                            color: Theme.alpha(Theme.clockText, del.sel ? 0.25 : 0.10)
                        }

                        // Función y descripción
                        Column {
                            id: info
                            x: root.keyColumn + 30 * root.u
                            width: parent.width - x - (actions.visible ? 140 : 28) * root.u
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4 * root.u

                            Row {
                                spacing: 10 * root.u

                                RyuText {
                                    id: funcText
                                    text: root.cap(del.modelData.func)
                                    size: root.px(21)
                                    weight: 600
                                    color: Theme.clockText
                                }

                                Rectangle {
                                    visible: del.modelData.kind === "hw" || del.modelData.kind === "nota"
                                    y: (funcText.height - height) / 2
                                    width: tagText.implicitWidth + 14 * root.u
                                    height: tagText.implicitHeight + 6 * root.u
                                    radius: height / 2
                                    color: Theme.alpha(Theme.primary, 0.25)

                                    RyuText {
                                        id: tagText
                                        anchors.centerIn: parent
                                        text: del.modelData.kind === "hw" ? "TECLADO" : "OTRO PROGRAMA"
                                        size: root.px(11)
                                        weight: 700
                                        color: Theme.clockText
                                    }
                                }
                            }

                            RyuText {
                                width: parent.width
                                text: root.cap(del.modelData.detail)
                                + (del.modelData.note !== "" ? "  •  " + root.cap(del.modelData.note) : "")
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                lineHeight: 1.1
                                size: root.px(18)
                                color: Theme.alpha(Theme.clockText, 0.58)
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.detail
                            hoverEnabled: true
                            onPositionChanged: mouse => root.hover(del.index, mapToItem(panel, mouse.x, mouse.y))
                            onClicked: {
                                root.current = del.index;
                                if (!editor.open) root.detail = true;
                            }
                        }

                        // Editar y eliminar (solo en la fila seleccionada)
                        Row {
                            id: actions
                            visible: del.sel && del.modelData.editable === true
                            anchors.right: parent.right
                            anchors.rightMargin: 18 * root.u
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8 * root.u

                            KeybindButton {
                                u: root.u
                                label: "✎"
                                marked: root.spot === 1
                                onClicked: root.edit(del.modelData)
                            }

                            KeybindButton {
                                u: root.u
                                label: "🗑"
                                marked: root.spot === 2
                                onClicked: root.askDelete(del.modelData)
                            }
                        }
                    }
                }
            }

            // Rueda del mouse: pasos más largos que los de serie (no con el detalle abierto)
            MouseArea {
                x: list.x
                y: list.y
                width: list.width
                height: list.height
                acceptedButtons: Qt.NoButton
                enabled: !root.detail
                onWheel: wheel => {
                    const min = list.originY;
                    const max = Math.max(min, list.originY + list.contentHeight - list.height);
                    list.contentY = Math.max(min, Math.min(max, list.contentY - wheel.angleDelta.y * 1.3));
                }
            }

            // ---------- Barra de scroll (se arrastra con clic) ----------
            Item {
                id: track
                visible: list.contentHeight > list.height && !root.detail
                x: list.x + list.width + 2 * root.u
                y: list.y
                width: 20 * root.u
                height: list.height

                readonly property real thumbH: Math.max(40 * root.u, list.height * list.height / list.contentHeight)
                readonly property real ratio: (list.contentY - list.originY) / Math.max(1, list.contentHeight - list.height)

                Rectangle {
                    id: thumb
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: (track.height - height) * Math.max(0, Math.min(1, track.ratio))
                    width: (drag.pressed || drag.containsMouse ? 8 : 5) * root.u
                    height: track.thumbH
                    radius: width / 2
                    color: Theme.alpha(Theme.clockText, drag.pressed ? 0.55 : 0.3)
                    Behavior on width { NumberAnimation { duration: 100 } }
                }

                MouseArea {
                    id: drag
                    anchors.fill: parent
                    hoverEnabled: true
                    property real grab: 0       // dónde se tomó la barra

                    function follow(y) {
                        root.scrollRatio((y - grab) / Math.max(1, track.height - track.thumbH));
                    }

                    onPressed: mouse => {
                        // Sobre la barra: se arrastra desde donde se tomó; fuera: salta ahí
                        const onThumb = mouse.y >= thumb.y && mouse.y <= thumb.y + thumb.height;
                        drag.grab = onThumb ? mouse.y - thumb.y : track.thumbH / 2;
                        drag.follow(mouse.y);
                    }
                    onPositionChanged: mouse => { if (drag.pressed) drag.follow(mouse.y); }
                }
            }

            // ---------- Sin resultados ----------
            RyuText {
                visible: root.rows.length === 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: list.y + 80 * root.u
                text: Keybinds.error !== "" ? Keybinds.error : "Sin resultados"
                size: root.px(22)
                color: Theme.alpha(Theme.clockText, 0.6)
            }

            // ---------- Detalle del atajo (solo teclado) ----------
            Rectangle {
                id: card
                visible: opacity > 0 && root.picked !== null
                opacity: root.detail ? 1 : 0
                scale: root.detail ? 1 : 0.95
                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

                // Al pasar de atajo con ↑ ↓ el contenido se desliza
                property int last: -1
                Connections {
                    target: root
                    function onCurrentChanged() {
                        if (root.detail) {
                            slideY.from = (root.current > card.last ? 1 : -1) * 36 * root.u;
                            slide.restart();
                        }
                        card.last = root.current;
                    }
                }
                ParallelAnimation {
                    id: slide
                    NumberAnimation { id: slideY; target: shift; property: "y"; to: 0; duration: 220; easing.type: Easing.OutCubic }
                    NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 220 }
                }
                x: list.x
                y: list.y
                width: list.width + 22 * root.u
                height: list.height
                radius: 20 * root.u
                color: Theme.alpha(Theme.background, 0.97)

                // Bloquea el mouse: ni mover, ni clic, ni rueda llegan a la lista
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.AllButtons
                    onWheel: wheel => wheel.accepted = true
                }

                Column {
                    id: body
                    anchors.centerIn: parent
                    width: parent.width - 100 * root.u
                    spacing: 10 * root.u
                    transform: Translate { id: shift }

                    // Atajo principal, grande
                    KeyCombo {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.picked !== null && root.picked.keys.length > 0
                        keys: root.picked ? root.mainKey(root.picked.keys) : ""
                        u: root.u
                        mul: 1.8
                        lit: true
                        step: detailDemo.keysDown
                    }

                    Item { width: 1; height: 10 * root.u }

                    RyuText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.picked ? root.cap(root.picked.func) : ""
                        size: root.px(32)
                        weight: 600
                        color: Theme.clockText
                    }

                    RyuText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.picked ? root.cap(root.picked.detail) : ""
                        size: root.px(22)
                        color: Theme.alpha(Theme.clockText, 0.75)
                    }

                    RyuText {
                        visible: root.picked !== null && root.picked.note !== ""
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.picked ? root.cap(root.picked.note) : ""
                        size: root.px(20)
                        color: Theme.primary
                    }

                    RyuText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.picked ? root.kindName(root.picked.kind) + "  •  " + root.picked.group : ""
                        size: root.px(16)
                        color: Theme.alpha(Theme.clockText, 0.45)
                    }

                    // Mini pantalla: muestra lo que hace el atajo
                    KeybindDemo {
                        id: detailDemo
                        keys: root.picked && root.picked.keys.length > 0 ? root.mainKey(root.picked.keys) : ""
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.picked !== null
                        u: root.u
                        kind: root.picked ? root.picked.kind : ""
                        arg: root.picked ? root.picked.arg : ""
                        name: root.picked ? root.picked.name : ""
                        playing: root.detail && Keybinds.shown
                    }

                    // Alternativas (si hay)
                    Column {
                        visible: root.picked !== null && root.altKeys(root.picked.keys).length > 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        topPadding: 14 * root.u
                        spacing: 10 * root.u

                        RyuText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "También funciona con"
                            size: root.px(16)
                            color: Theme.alpha(Theme.clockText, 0.5)
                        }

                        Repeater {
                            model: root.picked ? root.altKeys(root.picked.keys) : []

                            delegate: KeyCombo {
                                required property string modelData
                                anchors.horizontalCenter: parent.horizontalCenter
                                keys: modelData
                                u: root.u
                                mul: 1.15
                            }
                        }
                    }
                }
            }

            // ---------- Crear y editar ----------
            // Va debajo del buscador y se desplaza junto con la lista
            Item {
                x: list.x
                y: list.y
                width: list.width
                height: list.height
                clip: true
                z: 5

                KeybindEditor {
                    id: editor
                    y: list.headerItem ? list.headerItem.y - list.contentY : 0
                    width: parent.width
                    u: root.u
                    onOpenChanged: {
                        if (open) return;
                        root.spot = 0;
                        keys.forceActiveFocus();
                        Qt.callLater(list.positionViewAtBeginning);
                    }
                }
            }

            // ---------- Confirmar eliminación ----------
            FocusScope {
                id: confirm
                visible: root.doomed !== null
                anchors.fill: parent
                z: 6

                Keys.onPressed: event => {
                    event.accepted = true;
                    const k = event.key;
                    if (k === Qt.Key_Tab || k === Qt.Key_Backtab || k === Qt.Key_Left || k === Qt.Key_Right) {
                        root.sure = 1 - root.sure;
                    } else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && !event.isAutoRepeat) {
                        if (root.sure === 1) root.confirmDelete();
                        else root.cancelDelete();
                    } else if (k === Qt.Key_Escape) {
                        root.cancelDelete();
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onWheel: wheel => wheel.accepted = true
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: 620 * root.u
                    height: 220 * root.u
                    radius: 22 * root.u
                    color: Theme.background
                    border.width: 1
                    border.color: Theme.alpha(Theme.primary, 0.7)

                    Column {
                        anchors.centerIn: parent
                        spacing: 24 * root.u

                        RyuText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 560 * root.u
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            text: root.doomed ? "¿Eliminar «" + root.doomed.name + "»?" : ""
                            size: root.px(24)
                            weight: 600
                            color: Theme.clockText
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 12 * root.u

                            KeybindButton {
                                u: root.u
                                label: "Cancelar"
                                marked: root.sure === 0
                                onClicked: root.cancelDelete()
                            }

                            KeybindButton {
                                u: root.u
                                on: true
                                label: "Eliminar"
                                marked: root.sure === 1
                                onClicked: root.confirmDelete()
                            }
                        }
                    }
                }
            }

            // ---------- Pie ----------
            RyuText {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 50 * root.u
                text: Keybinds.busy ? "Guardando…"
                : root.detail ? "↑ ↓ otro atajo      Enter o Esc volver"
                : editor.open ? "Tab siguiente      Shift+Tab anterior      Enter elegir      Esc cancelar"
                : (Keybinds.notice !== "" ? Keybinds.notice + "      ·      " : "")
                + "↑ ↓ mover      ← → filtro      Enter detalle      Tab botones      Esc cerrar"
                size: root.px(17)
                color: Theme.alpha(Theme.clockText, 0.45)
            }
        }
    }
}
