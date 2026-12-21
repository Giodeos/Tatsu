import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Sección Escritorio de la rueda (Ryu 4.20k): diseño del lanzador y del selector de fondos, en vivo.
Item {
    id: root

    property real unit: 1
    property bool active: false

    function move(d) { list.move(d); }
    function moveH(d) { list.moveH(d); }
    function activate() { list.activate(); }
    function scrollBy(dy) { list.scrollBy(dy); }

    readonly property var rows: [
        { t: "title", text: "Lanzador · Super+Space" },
        { t: "choice", label: "Diseño", key: "desktop.launcherStyle", prop: "launcherStyle",
            opts: [{ id: "rings", label: "Anillos" }, { id: "grid", label: "Cuadrícula" }, { id: "wheel", label: "Nodos" }] },

            { t: "title", text: "Selector de fondos · Super+Ctrl+W" },
            { t: "choice", label: "Diseño", key: "desktop.wallpaperDesign", prop: "wallpaperDesign",
                opts: [{ id: "hive", label: "Colmena" }, { id: "gallery", label: "Galería" }, { id: "slices", label: "Rodajas" }, { id: "film", label: "Cinta" }] }
    ]

    WheelList {
        id: list
        anchors.fill: parent
        unit: root.unit
        active: root.active
        items: root.rows
    }
}
