import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Sección Textos de la rueda (Ryu 4.20k): cambios en vivo con scroll.
Item {
    id: root

    property real unit: 1
    property bool active: false

    function move(d) { list.move(d); }
    function moveH(d) { list.moveH(d); }
    function activate() { list.activate(); }
    function scrollBy(dy) { list.scrollBy(dy); }

    // "Tipo de letra" solo existe con la fuente de Ryu Shell
    readonly property bool ryuFont: SettingsPanel.textMode === "ryu"

    readonly property var rows: {
        const list = [
            { t: "choice", label: "Fuente", key: "fonts.mode", prop: "textMode",
                opts: [{ id: "ryu", label: "Ryu Shell" }, { id: "kde", label: "Seguir a KDE" }] }
        ];
        if (root.ryuFont) {
            list.push({ t: "choice", label: "Tipo de letra", key: "fonts.ui", prop: "textFamily",
                opts: [{ id: "Space Grotesk", label: "Space" }, { id: "Outfit", label: "Outfit" }, { id: "Rubik", label: "Rubik" }, { id: "Inter", label: "Inter" }] });
        }
        list.push({ t: "slider", label: "Tamaño", key: "fonts.scale", prop: "textScale", from: 80, to: 130, unit: " %" });
        list.push({ t: "choice", label: "Grosor", key: "fonts.bold", prop: "textBold",
            opts: [{ id: false, label: "Normal" }, { id: true, label: "Negrita" }] });
        list.push({ t: "choice", label: "Estilo", key: "fonts.italic", prop: "textItalic",
            opts: [{ id: false, label: "Normal" }, { id: true, label: "Cursiva" }] });
        list.push({ t: "slider", label: "Espaciado", key: "fonts.spacing", prop: "textSpacing", from: 0, to: 3, step: 0.1, decimals: 1, unit: " px" });
        return list;
    }

    WheelList {
        id: list
        anchors.fill: parent
        unit: root.unit
        active: root.active
        items: root.rows
    }
}
