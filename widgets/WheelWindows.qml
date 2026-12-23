import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Sección Ventanas y avisos de la rueda (Ryu 4.20k): notificaciones y avisos de volumen/brillo, en vivo.
// Las animaciones de KDE (botones que abren módulos de KDE) se quedan en el panel.
Item {
    id: root

    property real unit: 1
    property bool active: false

    function move(d) { list.move(d); }
    function moveH(d) { list.moveH(d); }
    function activate() { list.activate(); }
    function scrollBy(dy) { list.scrollBy(dy); }

    readonly property var rows: [
        { t: "title", text: "Ventanas" },
        { t: "slider", label: "Grosor del borde", key: "windows.borderWidth", prop: "windowBorder", from: 0, to: 8, unit: " px", zeroText: "Apagado" },

        { t: "title", text: "Notificaciones" },
        { t: "switch", label: "No molestar", key: "notif:dnd", get: function () { return Notifications.dnd; } },
        { t: "choice", label: "Duración del globo", key: "notifications.timeout", prop: "notifTimeout",
            opts: [{ id: 3, label: "3 s" }, { id: 5, label: "5 s" }, { id: 6, label: "6 s" }, { id: 8, label: "8 s" }, { id: 10, label: "10 s" }, { id: 15, label: "15 s" }] },

            { t: "title", text: "Avisos de volumen y brillo" },
            { t: "choice", label: "Duración", key: "osd.hideDelay", prop: "osdHideDelay",
                opts: [{ id: 1, label: "1 s" }, { id: 2, label: "2 s" }, { id: 3, label: "3 s" }, { id: 4, label: "4 s" }, { id: 5, label: "5 s" }] }
    ]

    WheelList {
        id: list
        anchors.fill: parent
        unit: root.unit
        active: root.active
        items: root.rows
    }
}
