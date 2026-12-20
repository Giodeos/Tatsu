import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Contenido de la sección Interruptores dentro del hexágono (Ryu 4.20k).
// Los tres actúan al instante, igual que en el panel completo.
Item {
    id: root

    property real unit: 1        // escala de pantalla (la pasa la rueda)
    property int cur: 0          // fila marcada por el teclado
    property bool active: false  // la rueda lo tiene abierto

    readonly property var items: [
        { id: "gamemode", label: "Gamemode" },
        { id: "fetch", label: "Fastfetch" },
        { id: "night", label: "Luz nocturna" }
    ]

    function isOn(id) {
        if (id === "gamemode") return GamingMode.active;
        if (id === "fetch") return Switches.fetchOn;
        return Switches.nightOn;
    }
    function toggleItem(id) {
        const on = !isOn(id);
        if (id === "gamemode") GamingMode.change(on);
        else if (id === "fetch") Switches.setFetch(on);
        else Switches.setNight(on);
    }

    // Los llama el teclado de la rueda
    function move(d) { cur = Math.max(0, Math.min(items.length - 1, cur + d)); }
    function activate() { toggleItem(items[cur].id); }

    onActiveChanged: {
        if (active) {
            cur = 0;
            Switches.refreshNight();
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * 0.86
        spacing: 10 * root.unit

        Repeater {
            model: root.items

            Rectangle {
                id: row
                required property var modelData
                required property int index

                width: parent.width
                height: 54 * root.unit
                radius: 12 * root.unit
                color: Theme.alpha(Theme.primary, root.cur === row.index ? 0.2 : 0.06)
                border.width: root.cur === row.index ? 1 : 0
                border.color: Theme.alpha(Theme.primary, 0.6)

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.cur = row.index
                    onClicked: root.toggleItem(row.modelData.id)
                }

                RyuText {
                    anchors.left: parent.left
                    anchors.leftMargin: 18 * root.unit
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label
                    size: Math.round(20 * root.unit)
                    color: Theme.surfaceText
                }

                RyuSwitch {
                    anchors.right: parent.right
                    anchors.rightMargin: 18 * root.unit
                    anchors.verticalCenter: parent.verticalCenter
                    scale: root.unit
                    transformOrigin: Item.Right
                    checked: root.isOn(row.modelData.id)
                    onToggled: root.toggleItem(row.modelData.id)
                }
            }
        }
    }
}
