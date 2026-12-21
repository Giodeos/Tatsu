import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Sección Barra de la rueda (Ryu 4.20k): cambios en vivo con scroll.
// Escritorios: un deslizador por pantalla conectada (o uno solo con una pantalla).
Item {
    id: root

    property real unit: 1
    property bool active: false

    function move(d) { list.move(d); }
    function moveH(d) { list.moveH(d); }
    function activate() { list.activate(); }
    function scrollBy(dy) { list.scrollBy(dy); }

    // Cambia solo si cambian las pantallas (no con cada ajuste de escritorios)
    readonly property string screensKey: SettingsPanel.wsScreens.join(",")

    function wsRow(name, label) {
        return { t: "slider", label: label, key: "ws:" + name, get: function () { return SettingsPanel.wsCount(name); }, from: 1, to: 10, unit: "" };
    }

    function wsRows() {
        const names = root.screensKey === "" ? [] : root.screensKey.split(",");
        if (names.length <= 1) {
            return [{ t: "slider", label: "Cuántos se ven", key: "workspaces.alwaysVisible", prop: "wsAlwaysVisible", from: 1, to: 10, unit: "" }];
        }
        return names.map(n => root.wsRow(n, n));
    }

    readonly property var rows: {
        const head = [
            { t: "choice", label: "Diseño", key: "bar.design", prop: "design",
                opts: [{ id: "ryuketsu", label: "Ryūketsu" }, { id: "nagare", label: "Nagare" }, { id: "shima", label: "Shima" }, { id: "tama", label: "Tama" }] },
                { t: "choice", label: "Posición", key: "bar.position", prop: "position",
                    opts: [{ id: "top", label: "Arriba" }, { id: "bottom", label: "Abajo" }, { id: "left", label: "Izquierda" }, { id: "right", label: "Derecha" }] },

                    { t: "title", text: "Color" },
                    { t: "slider", label: "Opacidad", key: "appearance.barOpacity", prop: "barOpacityPercent", from: 0, to: 100, unit: " %" },
                    { t: "slider", label: "Tinte", key: "appearance.barTintPercent", prop: "barTintPercent", from: 0, to: 100, unit: " %" },

                    { t: "title", text: "Medidas" },
                    { t: "slider", label: "Altura", key: "bar.height", prop: "barHeight", from: 32, to: 64, unit: " px" },
                    { t: "slider", label: "Íconos del motivo", key: "bar.motifIconSize", prop: "motifIconSize", from: 16, to: 40, unit: " px" },
                    { t: "slider", label: "Íconos del sistema", key: "bar.systemIconSize", prop: "systemIconSize", from: 16, to: 40, unit: " px" },
                    { t: "slider", label: "Grosor del marco", key: "bar.frameThickness", prop: "frameThickness", from: 2, to: 12, unit: " px" },
                    { t: "slider", label: "Separación", key: "bar.gap", prop: "barGap", from: 0, to: 24, unit: " px" },

                    { t: "title", text: "Escritorios" }
        ];
        return head.concat(root.wsRows());
    }

    WheelList {
        id: list
        anchors.fill: parent
        unit: root.unit
        active: root.active
        items: root.rows
    }
}
