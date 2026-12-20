import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Sección Apariencia de la rueda (Ryu 4.20k): cambios en vivo con scroll.
Item {
    id: root

    property real unit: 1
    property bool active: false

    function move(d) { list.move(d); }
    function moveH(d) { list.moveH(d); }
    function activate() { list.activate(); }
    function scrollBy(dy) { list.scrollBy(dy); }

    readonly property var rows: [
        { t: "choice", label: "Motivo", key: "appearance.motif", prop: "motif",
            opts: [{ id: "ryu", label: "Ryu" }, { id: "pacman", label: "Pac-Man" }, { id: "dragon", label: "Dragón/RPG" }] },
            { t: "choice", label: "Estilo", key: "appearance.surfaceStyle", prop: "surfaceStyle",
                opts: [{ id: "glass", label: "Glass" }, { id: "modern", label: "Modern" }, { id: "transparent", label: "Transparent" }] },
                { t: "choice", label: "Esquema matugen", key: "appearance.matugenScheme", prop: "matugenScheme",
                    opts: [{ id: "vibrant", label: "Vibrant" }, { id: "tonal-spot", label: "Tonal" }, { id: "expressive", label: "Express." }, { id: "fidelity", label: "Fidelity" }, { id: "content", label: "Content" }] },
                    { t: "slider", label: "Opacidad de paneles", key: "appearance.panelOpacity", prop: "panelOpacityPercent", from: 40, to: 100, unit: " %" },
                    { t: "slider", label: "Desenfoque", key: "appearance.blurStrength", prop: "blurStrength", from: 0, to: 100, unit: " %", zeroText: "Apagado" },
                    { t: "choice", label: "Barras de nivel", key: "appearance.levelBarStyle", prop: "levelBarStyle",
                        opts: [{ id: "flame", label: "Llama" }, { id: "pulsar", label: "Pulsar" }, { id: "comet", label: "Cometa" }, { id: "standard", label: "Estándar" }] }
    ]

    WheelList {
        id: list
        anchors.fill: parent
        unit: root.unit
        active: root.active
        items: root.rows
    }
}
