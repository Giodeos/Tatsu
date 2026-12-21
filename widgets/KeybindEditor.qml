pragma ComponentBehavior: Bound

import QtQuick
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Tarjeta para crear o editar un atajo
//  Tecla (clic para capturar), tipo, acción, título,
//  descripción y grupo. Guarda con scripts/ryu-keyedit.
// ============================================================

FocusScope {
    id: root

    property real u: 1
    property bool open: false
    property bool capturing: false

    property var line: null             // línea que se edita (null = nuevo)
    property var keyList: []
    property var states: ({})           // tecla -> respuesta de "who"
    property string tab: "ryu"
    property var action: null           // { kind, arg, label, group }
    property string group: ""
    property bool groupChosen: false    // el usuario cambió el grupo
    property string problem: ""
    property bool forced: false         // el motor avisó de un conflicto

    readonly property bool occupied: root.forced
    || root.keyList.some(k => (root.states[k]?.owners?.length ?? 0) > 0)
    readonly property bool complete: title.text.trim() !== ""
    && (root.tab === "cmd" ? command.text.trim() !== "" : root.action !== null)

    visible: root.open
    height: form.height + 112 * root.u

    function px(v) {
        return Math.max(11, Math.round(v * root.u));
    }

    function tabOf(kind) {
        return kind === "kde" ? "kwin" : kind;
    }

    // entry = null para crear; una fila del visor para editar
    function start(entry) {
        root.line = entry ? entry.n : null;
        root.keyList = entry ? entry.keys.slice() : [];
        root.states = ({});
        root.tab = entry ? root.tabOf(entry.kind) : "ryu";
        root.action = entry && entry.kind !== "cmd"
        ? { kind: entry.kind, arg: entry.arg, label: entry.name, group: entry.rawGroup } : null;
        command.text = entry && entry.kind === "cmd" ? entry.arg : "";
        title.text = entry ? entry.name : "";
        desc.text = entry ? entry.desc : "";
        combo.reset();
        root.group = entry ? entry.rawGroup : "";
        root.groupChosen = entry !== null;
        root.problem = "";
        root.forced = false;
        root.capturing = false;
        root.open = true;
        Keybinds.loadActions();
        root.keyList.forEach(k => Keybinds.ask(k, root.line));
        capturer.forceActiveFocus();
    }

    function finish() {
        root.capturing = false;
        root.open = false;
    }

    function addKey(key) {
        root.forced = false;
        if (root.keyList.indexOf(key) < 0) root.keyList = root.keyList.concat([key]);
        Keybinds.ask(key, root.line);
    }

    function dropKey(key) {
        root.forced = false;
        root.keyList = root.keyList.filter(k => k !== key);
    }

    function choose(a) {
        // Si la acción ya tiene línea, se pasa a editarla en vez de duplicarla
        if (root.line === null) {
            const found = Keybinds.all.find(r => r.kind === a.kind && r.arg === a.arg);
            if (found) {
                const added = root.keyList;
                root.start(found);
                added.forEach(k => root.addKey(k));
                combo.input.forceActiveFocus();
                return;
            }
        }
        root.action = a;
        if (title.text.trim() === "") title.text = a.label;
        if (!root.groupChosen) root.group = a.group;
    }

    function setTab(id) {
        if (root.tab === id) return;
        root.tab = id;
        root.action = null;
        combo.reset();
        if (!root.groupChosen) root.group = id === "cmd" ? Keybinds.cmdGroup : "";
    }

    // ---------- Recorrido con Tab ----------
    function stops() {
        const s = [capturer];
        for (let i = 0; i < keyRepeater.count; i++) {
            const line = keyRepeater.itemAt(i);
            s.push(line.chip);
            for (let j = 0; j < line.more.count; j++) s.push(line.more.itemAt(j));
        }
        s.push(typeRow, root.tab === "cmd" ? command.input : combo.input,
               title.input, desc.input, groupRow, cancelButton);
        if (saveButton.usable) s.push(saveButton);
        return s;
    }

    function step(dir) {
        const s = root.stops();
        let i = s.findIndex(item => item.activeFocus);
        if (i < 0) i = dir > 0 ? -1 : 0;
        root.capturing = false;
        s[(i + dir + s.length) % s.length].forceActiveFocus();
    }

    function stepTab(dir) {
        const ids = ["ryu", "kwin", "app", "cmd"];
        root.setTab(ids[(ids.indexOf(root.tab) + dir + ids.length) % ids.length]);
    }

    function stepGroup(dir) {
        const g = Keybinds.groups;
        if (g.length === 0) return;
        const i = g.indexOf(root.group);
        root.group = i < 0 ? g[dir > 0 ? 0 : g.length - 1] : g[(i + dir + g.length) % g.length];
        root.groupChosen = true;
    }

    function submit() {
        if (!root.complete || Keybinds.busy) return;
        root.problem = "";
        const cmd = root.tab === "cmd";
        Keybinds.save({
            n: root.line,
            keys: root.keyList,
            name: title.text,
            desc: desc.text,
            group: root.group,
            kind: cmd ? "cmd" : root.action.kind,
            arg: cmd ? command.text : root.action.arg,
            overwrite: root.occupied
        });
    }

    // Nombre de la tecla presionada, como se escribe en keybinds.conf
    function keyName(key) {
        if (key >= Qt.Key_A && key <= Qt.Key_Z) return String.fromCharCode(key);
        if (key >= Qt.Key_0 && key <= Qt.Key_9) return String.fromCharCode(key);
        const shifted = "!\"#$%&/()=".indexOf(String.fromCharCode(key));
        if (key < 128 && shifted >= 0) return "1234567890"[shifted];
        if (key >= Qt.Key_F1 && key <= Qt.Key_F35) return "F" + (key - Qt.Key_F1 + 1);
        const names = {};
        names[Qt.Key_Space] = "Space";
        names[Qt.Key_Tab] = "Tab";
        names[Qt.Key_Backtab] = "Tab";
        names[Qt.Key_Backspace] = "Backspace";
        names[Qt.Key_Return] = "Return";
        names[Qt.Key_Enter] = "Return";
        names[Qt.Key_Insert] = "Insert";
        names[Qt.Key_Delete] = "Delete";
        names[Qt.Key_Print] = "Print";
        names[Qt.Key_Home] = "Home";
        names[Qt.Key_End] = "End";
        names[Qt.Key_Left] = "Left";
        names[Qt.Key_Up] = "Up";
        names[Qt.Key_Right] = "Right";
        names[Qt.Key_Down] = "Down";
        names[Qt.Key_PageUp] = "PgUp";
        names[Qt.Key_PageDown] = "PgDn";
        return names[key] ?? "";
    }

    function capture(event) {
        const only = [Qt.Key_Shift, Qt.Key_Control, Qt.Key_Meta, Qt.Key_Alt, Qt.Key_AltGr,
        Qt.Key_Super_L, Qt.Key_Super_R];
        if (only.indexOf(event.key) >= 0) return;
        if (event.key === Qt.Key_Escape) {
            root.capturing = false;
            return;
        }
        const name = root.keyName(event.key);
        if (name === "") {
            root.problem = "Esa tecla no se puede usar en atajos";
            return;
        }
        const parts = [];
        if (event.modifiers & Qt.MetaModifier) parts.push("Super");
        if (event.modifiers & Qt.ControlModifier) parts.push("Ctrl");
        if (event.modifiers & Qt.AltModifier) parts.push("Alt");
        if (event.modifiers & Qt.ShiftModifier) parts.push("Shift");
        parts.push(name);
        root.problem = "";
        root.capturing = false;
        root.addKey(parts.join("+"));
    }

    Keys.onPressed: event => {
        event.accepted = true;
        if (event.key === Qt.Key_Tab) root.step(1);
        else if (event.key === Qt.Key_Backtab) root.step(-1);
        else if (event.key === Qt.Key_Escape) root.finish();
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !event.isAutoRepeat) root.submit();
    }

    Connections {
        target: Keybinds
        function onWhoChanged() {
            const w = Keybinds.who;
            if (!root.open || !w) return;
            const s = Object.assign({}, root.states);
            s[w.key] = w;
            root.states = s;
        }
        function onAnswered(result) {
            if (!root.open) return;
            if (result.ok) root.finish();
            else if (result.conflict) {
                root.forced = true;
                root.problem = "Ocupada por: " + result.conflict.map(o => o.name).join(", ");
            } else root.problem = result.error ?? "No se pudo guardar";
        }
    }

    // Fondo: bloquea el mouse para que nada llegue a la lista
    Rectangle {
        anchors.fill: parent
        radius: 22 * root.u
        color: Theme.background
        border.width: 1
        border.color: Theme.alpha(Theme.primary, 0.35)

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onWheel: wheel => wheel.accepted = false     // la rueda mueve la lista
            onClicked: { root.capturing = false; combo.reset(); root.forceActiveFocus(); }
        }
    }

    component Label: RyuText {
        size: root.px(18)
        color: Theme.alpha(Theme.clockText, 0.6)
    }

    Column {
        id: form
        z: 1                             // la lista desplegable pasa sobre los botones
        x: 30 * root.u
        y: 22 * root.u
        width: parent.width - 60 * root.u
        spacing: 12 * root.u

        RyuText {
            text: root.line === null ? "Nuevo atajo" : "Editar atajo"
            size: root.px(28)
            weight: 700
            color: Theme.clockText
        }

        // ---------- Tecla ----------
        Rectangle {
            width: parent.width
            height: 56 * root.u
            radius: 16 * root.u
            color: Theme.alpha(Theme.primary, root.capturing ? 0.22 : 0.07)
            border.width: capturer.activeFocus ? 3 : 1
            border.color: capturer.activeFocus ? Theme.clockText : Theme.alpha(Theme.primary, root.capturing ? 0.9 : 0.35)

            RyuText {
                anchors.centerIn: parent
                text: root.capturing ? "Presiona la combinación…  (Esc cancela)"
                : (root.keyList.length > 0 ? "Enter o clic para capturar otra tecla" : "Enter o clic para capturar")
                size: root.px(21)
                color: Theme.clockText
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    capturer.forceActiveFocus();
                    root.capturing = true;
                }
            }

            Item {
                id: capturer
                onActiveFocusChanged: if (!activeFocus) root.capturing = false
                Keys.onPressed: event => {
                    if (root.capturing) {
                        event.accepted = true;
                        if (!event.isAutoRepeat) root.capture(event);
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                        event.accepted = true;
                        if (!event.isAutoRepeat) root.capturing = true;
                    }
                }
            }
        }

        // Teclas elegidas y su estado
        Repeater {
            id: keyRepeater
            model: root.keyList

            delegate: Flow {
                id: keyLine
                required property string modelData
                readonly property var state: root.states[keyLine.modelData] ?? null
                property alias chip: chipButton
                property alias more: suggestions

                width: parent.width
                spacing: 10 * root.u

                KeybindButton {
                    id: chipButton
                    u: root.u
                    on: true
                    label: keyLine.modelData + "   ✕"
                    onClicked: {
                        capturer.forceActiveFocus();
                        root.dropKey(keyLine.modelData);
                    }
                }

                Label {
                    height: 40 * root.u
                    verticalAlignment: Text.AlignVCenter
                    text: {
                        const s = keyLine.state;
                        if (!s) return "Comprobando…";
                        if (s.error) return "⚠ " + s.error;
                        if (s.owners.length === 0) return "✔ Libre";
                        return "⚠ Ocupada por: " + s.owners.map(o => o.name
                        + (o.source === "kde" ? " (KDE)" : "")).join(", ");
                    }
                    color: keyLine.state && (keyLine.state.error || keyLine.state.owners.length > 0)
                    ? Theme.primary : Theme.alpha(Theme.clockText, 0.6)
                }

                Repeater {
                    id: suggestions
                    model: keyLine.state?.suggestions ?? []

                    delegate: KeybindButton {
                        required property string modelData
                        u: root.u
                        label: "Usar " + modelData
                        onClicked: {
                            const old = keyLine.modelData;
                            const next = modelData;
                            capturer.forceActiveFocus();
                            root.dropKey(old);
                            root.addKey(next);
                        }
                    }
                }
            }
        }

        // ---------- Tipo ----------
        Row {
            id: typeRow
            spacing: 8 * root.u
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left) root.stepTab(-1);
                else if (event.key === Qt.Key_Right) root.stepTab(1);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.step(1);
                else return;
                event.accepted = true;
            }

            Repeater {
                model: [{ id: "ryu", label: "Tatsu" }, { id: "kwin", label: "Ventanas (KDE)" },
                { id: "app", label: "Aplicación" }, { id: "cmd", label: "Comando" }]

                delegate: KeybindButton {
                    required property var modelData
                    u: root.u
                    label: modelData.label
                    on: root.tab === modelData.id
                    marked: typeRow.activeFocus && root.tab === modelData.id
                    onClicked: root.setTab(modelData.id)
                }
            }
        }

        // ---------- Acción ----------
        KeybindField {
            id: command
            visible: root.tab === "cmd"
            width: parent.width
            u: root.u
            hint: "Escribe el comando"
        }

        KeybindCombo {
            id: combo
            visible: root.tab !== "cmd"
            width: parent.width
            u: root.u
            z: 10
            options: Keybinds.actions.filter(a => root.tabOf(a.kind) === root.tab)
            current: root.action
            hint: Keybinds.actions.length === 0 ? "Cargando acciones…" : "Elige una acción (escribe para filtrar)"
            onChosen: a => root.choose(a)
        }

        // ---------- Datos ----------
        KeybindField {
            id: title
            width: parent.width
            u: root.u
            hint: "Título (obligatorio)"
        }

        KeybindField {
            id: desc
            width: parent.width
            u: root.u
            hint: "Descripción (opcional)"
        }

        Label {
            text: (root.group !== "" ? "Grupo" : "Grupo (automático)") + (groupRow.activeFocus ? "   ◀ ▶" : "")
            color: groupRow.activeFocus ? Theme.primary : Theme.alpha(Theme.clockText, 0.6)
        }

        Flow {
            id: groupRow
            width: parent.width
            spacing: 8 * root.u
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) root.stepGroup(-1);
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) root.stepGroup(1);
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.step(1);
                else return;
                event.accepted = true;
            }

            Repeater {
                model: Keybinds.groups

                delegate: KeybindButton {
                    required property string modelData
                    u: root.u
                    label: modelData.charAt(0) + modelData.slice(1).toLowerCase()
                    on: root.group === modelData
                    marked: groupRow.activeFocus && root.group === modelData
                    onClicked: {
                        root.group = modelData;
                        root.groupChosen = true;
                    }
                }
            }
        }
    }

    // ---------- Botones ----------
    Label {
        x: 30 * root.u
        anchors.verticalCenter: buttons.verticalCenter
        width: buttons.x - x - 16 * root.u
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
        color: Theme.primary
        text: root.problem
    }

    Row {
        id: buttons
        anchors.right: parent.right
        anchors.rightMargin: 30 * root.u
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20 * root.u
        spacing: 10 * root.u

        KeybindButton {
            id: cancelButton
            u: root.u
            label: "Cancelar"
            onClicked: root.finish()
        }

        KeybindButton {
            id: saveButton
            u: root.u
            on: true
            usable: root.complete && !Keybinds.busy
            label: Keybinds.busy ? "Guardando…"
            : root.occupied ? "Sobrescribir" : root.line === null ? "Añadir" : "Guardar"
            onClicked: root.submit()
        }
    }
}
