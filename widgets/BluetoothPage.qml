import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Pestaña "Bluetooth" del menú
//  Interruptor · Conectados (✕ desconectar, batería si hay)
//  Emparejados (Conectar) · Encontrados al buscar (Emparejar)
//  Buscar / Detener · Ajustes de Bluetooth de KDE.
// ============================================================

Column {
    id: root

    spacing: Theme.spacing.md

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: root.adapter !== null && root.adapter.enabled
    readonly property var all: root.adapter ? root.adapter.devices.values : []

    readonly property var connectedList: root.all.filter(d => d.connected)
    readonly property var pairedList: root.all.filter(d => !d.connected && (d.paired || d.bonded))
    readonly property var foundList: root.all.filter(d => !d.connected && !d.paired && !d.bonded && d.name !== "")

    // Al cerrar la pestaña, deja de buscar
    Component.onDestruction: if (root.adapter && root.adapter.discovering) root.adapter.discovering = false

    // Ícono según el tipo de dispositivo
    function glyphFor(d) {
        const i = (d.icon || "").toLowerCase();
        if (i.indexOf("headset") >= 0 || i.indexOf("headphone") >= 0) return 0xF02CB;
        if (i.indexOf("audio") >= 0 || i.indexOf("speaker") >= 0) return 0xF04C3;
        if (i.indexOf("gaming") >= 0 || i.indexOf("joystick") >= 0) return 0xF0297;
        if (i.indexOf("phone") >= 0) return 0xF011C;
        if (i.indexOf("keyboard") >= 0) return 0xF030C;
        if (i.indexOf("mouse") >= 0) return 0xF037D;
        return 0xF00AF;
    }

    // ---------- Interruptor ----------
    component Switch: Rectangle {
        id: sw
        property bool checked: false
        signal toggled()

        width: 44
        height: 24
        radius: 12
        color: sw.checked ? Theme.primary : Theme.alpha(Theme.primary, 0.25)
        Behavior on color { ColorAnimation { duration: Theme.anim.fast } }

        Rectangle {
            x: sw.checked ? sw.width - width - 3 : 3
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: 9
            color: Theme.surfaceContainer
            Behavior on x { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }
        }

        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: sw.toggled() }
    }

    // ---------- Fila de dispositivo ----------
    component DeviceRow: Rectangle {
        id: row

        property var device: null
        property bool highlighted: false
        property string action: ""          // "x" | "Conectar" | "Emparejar"
        signal acted()

        readonly property string status: {
            if (!row.device) return "";
            if (row.device.state === BluetoothDeviceState.Connecting) return "Conectando…";
            if (row.device.state === BluetoothDeviceState.Disconnecting) return "Desconectando…";
            if (row.device.pairing) return "Emparejando…";
            if (row.device.connected) {
                const bat = row.device.batteryAvailable ? " · " + Math.round(row.device.battery * 100) + "%" : "";
                return "Conectado" + bat;
            }
            return "";
        }

        width: root.width
        height: 44
        radius: Theme.radius.lg
        color: row.highlighted ? Theme.alpha(Theme.primary, 0.16) : "transparent"

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Rectangle {
                width: 30
                height: 30
                radius: 15
                color: Theme.alpha(Theme.primary, 0.18)

                Text {
                    anchors.centerIn: parent
                    text: row.device ? String.fromCodePoint(root.glyphFor(row.device)) : ""
                    font.family: Theme.font.icons
                    font.pixelSize: 16
                    color: row.highlighted ? Theme.primary : Theme.surfaceVariantText
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                RyuText {
                    width: root.width - 140
                    elide: Text.ElideRight
                    text: row.device ? (row.device.name || row.device.deviceName) : ""
                    size: Theme.font.sm
                    color: Theme.surfaceText
                }
                RyuText {
                    visible: row.status !== ""
                    text: row.status
                    size: Theme.font.xs
                    color: Theme.secondary
                }
            }
        }

        // Acción a la derecha
        Rectangle {
            visible: row.action === "x"
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            height: 28
            radius: 14
            color: xHover.hovered ? Theme.alpha(Theme.primary, 0.16) : "transparent"
            border.width: 1
            border.color: Theme.alpha(Theme.primary, 0.45)

            Text {
                anchors.centerIn: parent
                text: String.fromCodePoint(0xF0156)       // ✕
                font.family: Theme.font.icons
                font.pixelSize: 14
                color: Theme.surfaceText
            }

            HoverHandler { id: xHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: row.acted() }
        }

        RyuText {
            visible: row.action !== "x" && row.action !== ""
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: row.action
            size: Theme.font.xs
            weight: Theme.font.medium
            color: actHover.hovered ? Theme.clockText : Theme.primary

            HoverHandler { id: actHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: row.acted() }
        }
    }

    // ---------- Encabezado ----------
    Item {
        width: parent.width
        height: 24

        RyuText {
            anchors.verticalCenter: parent.verticalCenter
            text: root.on ? "Bluetooth activado" : "Bluetooth apagado"
            size: Theme.font.sm
            color: Theme.surfaceText
        }

        Switch {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: root.on
            onToggled: if (root.adapter) root.adapter.enabled = !root.adapter.enabled
        }
    }

    // ---------- Conectados ----------
    Column {
        visible: root.on && root.connectedList.length > 0
        width: parent.width
        spacing: 2

        Repeater {
            model: root.connectedList
            delegate: DeviceRow {
                required property var modelData
                device: modelData
                highlighted: true
                action: "x"
                onActed: modelData.disconnect()
            }
        }
    }

    // ---------- Emparejados ----------
    Column {
        visible: root.on && root.pairedList.length > 0
        width: parent.width
        spacing: 0

        Repeater {
            model: root.pairedList
            delegate: DeviceRow {
                required property var modelData
                device: modelData
                action: "Conectar"
                onActed: modelData.connect()
            }
        }
    }

    // ---------- Encontrados al buscar ----------
    Column {
        visible: root.on && root.adapter.discovering && root.foundList.length > 0
        width: parent.width
        spacing: 0

        RyuText {
            leftPadding: 10
            text: "ENCONTRADOS"
            size: Theme.font.xs
            font.letterSpacing: 0.6
            color: Theme.surfaceVariantText
        }

        Repeater {
            model: root.foundList
            delegate: DeviceRow {
                required property var modelData
                device: modelData
                action: "Emparejar"
                onActed: modelData.pair()
            }
        }
    }

    // ---------- Buscar · Ajustes ----------
    Item {
        width: parent.width
        height: 26

        Rectangle {
            id: scanBtn
            visible: root.on
            readonly property bool scanning: root.adapter !== null && root.adapter.discovering
            width: scanText.implicitWidth + 24
            height: 26
            radius: 13
            color: scanHover.hovered ? Theme.alpha(Theme.primary, 0.2) : Theme.alpha(Theme.primary, 0.12)
            border.width: 1
            border.color: Theme.alpha(Theme.primary, 0.4)

            RyuText {
                id: scanText
                anchors.centerIn: parent
                text: scanBtn.scanning ? "Detener" : "Buscar"
                size: Theme.font.xs
                color: Theme.surfaceText
            }

            HoverHandler { id: scanHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: if (root.adapter) root.adapter.discovering = !root.adapter.discovering }
        }

        RyuText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Ajustes de KDE →"
            size: Theme.font.xs
            color: setHover.hovered ? Theme.clockText : Theme.primary

            HoverHandler { id: setHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Apps.run(["kcmshell6", "kcm_bluetooth"], "kcm_bluetooth") }
        }
    }
}