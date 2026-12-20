import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Sección Dock de la rueda (Ryu 4.20k): 19 controles en una lista con scroll.
Item {
    id: root

    property real unit: 1
    property bool active: false

    function move(d) { list.move(d); }
    function moveH(d) { list.moveH(d); }
    function activate() { list.activate(); }
    function scrollBy(dy) { list.scrollBy(dy); }

    function alignOpts() {
        const p = SettingsPanel.dockPosition;
        if (p === "top" || p === "bottom") return [{ id: "start", label: "Inicio" }];
        if (p === "right") return [{ id: "start", label: "Inicio" }, { id: "end", label: "Final" }];
        return [{ id: "start", label: "Inicio" }, { id: "center", label: "Centro" }, { id: "end", label: "Final" }];
    }

    readonly property var rows: [
        { t: "switch", label: "Mostrar el dock", key: "dock.show", prop: "dockShow" },
        { t: "switch", label: "Botón de ajustes", key: "dock.settingsButton", prop: "dockSettingsButton" },
        { t: "choice", label: "Posición", key: "dock.position", prop: "dockPosition",
            opts: [{ id: "left", label: "Izquierda" }, { id: "right", label: "Derecha" }, { id: "top", label: "Arriba" }, { id: "bottom", label: "Abajo" }] },
            { t: "choice", label: "Alineación", key: "dock.alignment", prop: "dockAlignmentEff", opts: function () { return root.alignOpts(); } },

            { t: "title", text: "Medidas" },
            { t: "slider", label: "Íconos", key: "dock.iconSize", prop: "dockIconSize", from: 24, to: 72, unit: " px" },
            { t: "slider", label: "Separación", key: "dock.itemSpacing", prop: "dockItemSpacing", from: 0, to: 24, unit: " px" },
            { t: "slider", label: "Relleno", key: "dock.padding", prop: "dockPadding", from: 0, to: 24, unit: " px" },
            { t: "slider", label: "Margen", key: "dock.margin", prop: "dockMargin", from: 0, to: 40, unit: " px" },
            { t: "slider", label: "Ampliación", key: "dock.magnify", prop: "dockMagnify", from: 100, to: 200, unit: " %" },

            { t: "title", text: "Aspecto" },
            { t: "switch", label: "Fondo", key: "dock.showBackground", prop: "dockShowBackground" },
            { t: "switch", label: "Marco", key: "dock.showBorder", prop: "dockShowBorder" },
            { t: "choice", label: "Indicador", key: "dock.indicator", prop: "dockIndicator",
                opts: [{ id: "line", label: "Línea" }, { id: "dot", label: "Círculo" }] },
                { t: "choice", label: "Animación al abrir", key: "dock.launchStyle", prop: "dockLaunchStyle",
                    opts: [{ id: "wiggle", label: "Balanceo" }, { id: "bounce", label: "Salto" }, { id: "pulse", label: "Pulso" }, { id: "none", label: "Ninguna" }] },
                    { t: "switch", label: "Humo al quitar", key: "dock.poof", prop: "dockPoof" },
                    { t: "switch", label: "Nombres", key: "dock.showLabels", prop: "dockShowLabels" },

                    { t: "title", text: "Comportamiento" },
                    { t: "switch", label: "Autoocultar", key: "dock.autoHide", prop: "dockAutoHide" },
                    { t: "switch", label: "Ocultar en Gaming", key: "dock.hideInGaming", prop: "dockHideInGaming" },
                    { t: "switch", label: "Reservar espacio", key: "dock.reserveSpace", prop: "dockReserveSpace" }
    ]

    WheelList {
        id: list
        anchors.fill: parent
        unit: root.unit
        active: root.active
        items: root.rows
    }
}
