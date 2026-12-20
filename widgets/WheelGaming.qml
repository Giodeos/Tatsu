import QtQuick
import qs.theme
import qs.services
import qs.widgets

// Contenido de la sección Modo Gaming dentro del hexágono (Ryu 4.20k).
// Todo actúa al instante, igual que en el panel completo.
// «Controles recordados» se queda solo en el panel.
Item {
    id: root

    property real unit: 1        // escala de pantalla (la pasa la rueda)
    property bool active: false  // la rueda lo tiene abierto
    property int cur: 0          // fila marcada por el teclado

    readonly property var launchers: [
        { id: "steam", label: "Steam" },
        { id: "heroic", label: "Heroic" },
        { id: "heronite", label: "Heronite" }
    ]
    readonly property var waits: GameSettings.waitOptions
    readonly property int waitRow: launchers.length   // la última fila es la espera

    function installed(id) { return GameSettings.isInstalled(id); }
    function isOn(id) { return installed(id) && GameSettings.launcher === id; }
    function toggleLauncher(id) {
        if (!installed(id)) return;
        GameSettings.setLauncher(isOn(id) ? "none" : id);
    }
    function shiftWait(d, wrap) {
        const n = waits.length;
        if (n === 0) return;
        let i = waits.indexOf(GameSettings.waitMinutes);
        if (i < 0) i = 0;
        i += d;
        i = wrap ? (i + n) % n : Math.max(0, Math.min(n - 1, i));
        GameSettings.setWait(waits[i]);
    }

    // Los llama el teclado de la rueda
    function move(d) { cur = Math.max(0, Math.min(waitRow, cur + d)); }
    function moveH(d) { if (cur === waitRow) shiftWait(d, false); }
    function activate() {
        if (cur < launchers.length) toggleLauncher(launchers[cur].id);
        else shiftWait(1, true);
    }

    onActiveChanged: {
        if (active) {
            cur = 0;
            GameSettings.refresh();
        }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width * 0.86
        spacing: 8 * root.unit

        RyuText {
            text: "Lanzador por defecto"
            size: Math.round(15 * root.unit)
            color: Theme.surfaceVariantText
        }

        Repeater {
            model: root.launchers

            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property bool ok: root.installed(row.modelData.id)

                width: parent.width
                height: 46 * root.unit
                radius: 12 * root.unit
                color: Theme.alpha(Theme.primary, root.cur === row.index ? 0.2 : 0.06)
                border.width: root.cur === row.index ? 1 : 0
                border.color: Theme.alpha(Theme.primary, 0.6)

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.cur = row.index
                    onClicked: root.toggleLauncher(row.modelData.id)
                }

                RyuText {
                    anchors.left: parent.left
                    anchors.leftMargin: 18 * root.unit
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.label + (row.ok ? "" : " (no instalado)")
                    size: Math.round(18 * root.unit)
                    color: row.ok ? Theme.surfaceText : Theme.surfaceVariantText
                }

                RyuSwitch {
                    anchors.right: parent.right
                    anchors.rightMargin: 18 * root.unit
                    anchors.verticalCenter: parent.verticalCenter
                    scale: root.unit
                    transformOrigin: Item.Right
                    enabled: row.ok
                    checked: root.isOn(row.modelData.id)
                    onToggled: root.toggleLauncher(row.modelData.id)
                }
            }
        }

        RyuText {
            text: "Espera al salir a mano (minutos)"
            size: Math.round(15 * root.unit)
            color: Theme.surfaceVariantText
        }

        Rectangle {
            id: waitBox
            width: parent.width
            height: 46 * root.unit
            radius: 12 * root.unit
            color: Theme.alpha(Theme.primary, root.cur === root.waitRow ? 0.2 : 0.06)
            border.width: root.cur === root.waitRow ? 1 : 0
            border.color: Theme.alpha(Theme.primary, 0.6)

            Row {
                anchors.fill: parent
                anchors.margins: 6 * root.unit
                spacing: 6 * root.unit

                Repeater {
                    model: root.waits

                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool sel: chip.modelData === GameSettings.waitMinutes

                        width: (parent.width - (root.waits.length - 1) * parent.spacing) / Math.max(1, root.waits.length)
                        height: parent.height
                        radius: 9 * root.unit
                        color: chip.sel ? Theme.primary : Theme.alpha(Theme.primary, 0.12)

                        RyuText {
                            anchors.centerIn: parent
                            text: String(chip.modelData)
                            size: Math.round(17 * root.unit)
                            color: chip.sel ? Theme.primaryText : Theme.surfaceText
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.cur = root.waitRow
                            onClicked: GameSettings.setWait(chip.modelData)
                        }
                    }
                }
            }
        }
    }
}
