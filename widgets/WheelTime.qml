import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Sección Tiempo de la rueda (Ryu 4.20k): solo el Reloj, en vivo y con scroll.
// El calendario (dirección iCal) y el clima (buscar ciudad) piden escribir y se quedan en el panel.
Item {
    id: root

    property real unit: 1
    property bool active: false

    function move(d) { list.move(d); }
    function moveH(d) { list.moveH(d); }
    function activate() { list.activate(); }
    function scrollBy(dy) { list.scrollBy(dy); }

    // El sufijo solo existe con el formato de 12 horas
    readonly property bool is12h: SettingsPanel.clockFormat === "12h"

    readonly property var rows: {
        const list = [
            { t: "title", text: "Reloj" },
            { t: "choice", label: "Formato de hora", key: "clock.format", prop: "clockFormat",
                opts: [{ id: "12h", label: "12 horas" }, { id: "24h", label: "24 horas" }] },
                { t: "choice", label: "Cero inicial", key: "clock.leadingZero", prop: "clockLeadingZero",
                    opts: [{ id: true, label: "Sí (09:47)" }, { id: false, label: "No (9:47)" }] }
        ];
        if (root.is12h) {
            list.push({ t: "choice", label: "Sufijo", key: "clock.suffix", prop: "clockSuffix",
                opts: [{ id: "off", label: "Oculto" }, { id: "a.m.", label: "a.m./p.m." }, { id: "am", label: "am/pm" }, { id: "AM", label: "AM/PM" }] });
        }
        list.push({ t: "choice", label: "Año en la fecha", key: "clock.showYear", prop: "clockShowYear",
            opts: [{ id: false, label: "No" }, { id: true, label: "Sí" }] });
        list.push({ t: "choice", label: "Fecha larga", key: "clock.longDate", prop: "clockLongDate",
            opts: [{ id: "hover", label: "Ratón" }, { id: "click", label: "Clic" }, { id: "never", label: "Nunca" }] });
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
