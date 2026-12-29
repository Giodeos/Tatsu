import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Pestaña "Red" del menú
//  Cable: nombre, IP y velocidad (bajada/subida) en vivo.
//  Wi-Fi: interruptor; si está encendido, redes cercanas
//  (primero las que la tarjeta ya conoce, al instante; luego
//  se actualizan con escaneo cada 10 s). Botón "Actualizar"
//  para escanear de nuevo en el momento.
//  Red con candado → contraseña ahí mismo (con ojo para
//  verla) + Conectar. Red abierta o guardada → un clic.
//  La conexión la hace el servicio Network (termina aunque
//  se cierre el menú, corta rápido si la clave no sirve y
//  borra el registro de una red nueva que falló).
//  Solo mide la velocidad mientras la pestaña está abierta.
//  fakeNetworks: redes de ejemplo que se agregan a la lista
//  (solo las usa la vista previa de Ajustes; en la shell real
//  queda vacía).
// ============================================================

Column {
    id: root

    spacing: Theme.spacing.md

    // Redes de ejemplo para la vista previa:
    // [{ inUse: false, ssid: "...", signal: 60, secure: true }]
    property var fakeNetworks: []

    // ---------- Conexión principal: interfaz e IP ----------
    property string iface: ""
    property string ip: ""

    Process {
        id: routeProc
        running: true
        command: ["sh", "-c", "ip -4 route get 1.1.1.1 2>/dev/null | head -n 1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = this.text;
                const dev = t.match(/dev\s+(\S+)/);
                const src = t.match(/src\s+(\S+)/);
                root.iface = dev ? dev[1] : "";
                root.ip = src ? src[1] : "";
            }
        }
    }

    Connections {
        target: Network
        function onWiredConnectedChanged() { routeProc.running = true; }
        function onWifiConnectedChanged() { routeProc.running = true; }
        function onWifiStatusChanged() {
            if (Network.wifiStatus === "Conectado") root.selected = "";
            if (!Network.wifiBusy && !scanProc.running) scanProc.running = true;
        }
    }

    // ---------- Velocidad ----------
    property real rxRate: 0
    property real txRate: 0
    property real lastRx: -1
    property real lastTx: -1

    FileView { id: rxFile; path: root.iface ? "/sys/class/net/" + root.iface + "/statistics/rx_bytes" : ""; blockLoading: true; printErrors: false }
    FileView { id: txFile; path: root.iface ? "/sys/class/net/" + root.iface + "/statistics/tx_bytes" : ""; blockLoading: true; printErrors: false }

    Timer {
        interval: 1000
        running: root.iface !== ""
        repeat: true
        onTriggered: {
            rxFile.reload();
            txFile.reload();
            const rx = Number(rxFile.text()) || 0;
            const tx = Number(txFile.text()) || 0;
            if (root.lastRx >= 0) {
                root.rxRate = Math.max(0, rx - root.lastRx);
                root.txRate = Math.max(0, tx - root.lastTx);
            }
            root.lastRx = rx;
            root.lastTx = tx;
        }
    }

    function speed(bps) {
        if (bps >= 1048576) return (bps / 1048576).toFixed(1).replace(".", ",") + " MB/s";
        if (bps >= 1024) return Math.round(bps / 1024) + " KB/s";
        return Math.round(bps) + " B/s";
    }

    // ---------- Wi-Fi: redes cercanas ----------
    property var networks: []
    property string selected: ""          // SSID elegido (con candado)
    property bool showPassword: false
    property bool firstScan: true         // la primera lectura no escanea (instantánea)
    property bool forceScan: false        // botón "Actualizar"

    onSelectedChanged: root.showPassword = false

    // Separa una línea de "nmcli -t" respetando los ":" escapados
    function splitTerse(line) {
        const out = [];
        let cur = "";
        for (let i = 0; i < line.length; i++) {
            const c = line[i];
            if (c === "\\" && i + 1 < line.length) { cur += line[++i]; continue; }
            if (c === ":") { out.push(cur); cur = ""; continue; }
            cur += c;
        }
        out.push(cur);
        return out;
    }

    function refreshNetworks() {
        if (scanProc.running) return;
        root.forceScan = true;
        scanProc.running = true;
    }

    Timer {
        interval: 10000
        running: Network.wifiEnabled
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!scanProc.running) scanProc.running = true
    }

    Process {
        id: scanProc
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list",
        "--rescan", root.firstScan ? "no" : root.forceScan ? "yes" : "auto"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {};
                const list = [];
                const lines = this.text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    if (lines[i] === "") continue;
                    const f = root.splitTerse(lines[i]);
                    const ssid = f[1] || "";
                    if (ssid === "" || seen[ssid]) continue;
                    seen[ssid] = true;
                    list.push({
                        inUse: f[0] === "*",
                        ssid: ssid,
                        signal: Number(f[2]) || 0,
                              secure: (f[3] || "") !== "" && f[3] !== "--"
                    });
                }
                list.sort((a, b) => (b.inUse - a.inUse) || (b.signal - a.signal));
                root.networks = list.slice(0, 6);
                root.forceScan = false;

                // Tras la lectura rápida, una con escaneo de inmediato
                if (root.firstScan) {
                    root.firstScan = false;
                    scanProc.running = true;
                }
            }
        }
    }

    function connectTo(ssid, password) {
        Network.connectWifi(ssid, password);
    }

    function signalGlyph(s) {
        if (s >= 75) return 0xF0928;
        if (s >= 50) return 0xF0925;
        if (s >= 25) return 0xF0922;
        return 0xF091F;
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

    // ---------- Conexión principal ----------
    Rectangle {
        width: parent.width
        height: 46
        radius: Theme.radius.lg
        color: Theme.alpha(Theme.primary, 0.16)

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
                    text: String.fromCodePoint(Network.wiredConnected ? 0xF0317 : Network.wifiConnected ? 0xF05A9 : 0xF0319)
                    font.family: Theme.font.icons
                    font.pixelSize: 16
                    color: Theme.primary
                }
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1

                RyuText {
                    width: root.width - 70
                    elide: Text.ElideRight
                    text: Network.wiredConnected ? Network.wiredName
                    : Network.wifiConnected ? Network.wifiName
                    : "Sin conexión"
                    size: Theme.font.sm
                    color: Theme.surfaceText
                }
                RyuText {
                    visible: Network.online
                    text: "Conectado" + (root.ip !== "" ? " · " + root.ip : "")
                    size: Theme.font.xs
                    color: Theme.secondary
                }
            }
        }
    }

    // ---------- Velocidad ----------
    Row {
        visible: Network.online
        width: parent.width
        spacing: Theme.spacing.sm

        Repeater {
            model: [
                { label: "Descarga", value: root.speed(root.rxRate) },
                { label: "Subida", value: root.speed(root.txRate) }
            ]

            delegate: Rectangle {
                id: box
                required property var modelData
                width: (root.width - Theme.spacing.sm) / 2
                height: 50
                radius: Theme.radius.lg
                color: Theme.alpha(Theme.primary, 0.08)

                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    RyuText {
                        text: box.modelData.label
                        size: Theme.font.xs
                        color: Theme.surfaceVariantText
                    }
                    Text {
                        text: box.modelData.value
                        font.family: NumStyle.family
                        font.pixelSize: NumStyle.level.size
                        font.weight: NumStyle.level.weight
                        color: Theme.clockText
                    }
                }
            }
        }
    }

    // ---------- Interruptor Wi-Fi ----------
    Item {
        width: parent.width
        height: 24

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 10

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: String.fromCodePoint(Network.wifiEnabled ? 0xF05A9 : 0xF05AA)
                font.family: Theme.font.icons
                font.pixelSize: 16
                color: Network.wifiEnabled ? Theme.primary : Theme.surfaceVariantText
            }
            RyuText {
                anchors.verticalCenter: parent.verticalCenter
                text: Network.wifiEnabled ? "Wi-Fi encendido" : "Wi-Fi apagado"
                size: Theme.font.sm
                color: Network.wifiEnabled ? Theme.surfaceText : Theme.surfaceVariantText
            }
        }

        Switch {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: Network.wifiEnabled
            onToggled: Quickshell.execDetached(["nmcli", "radio", "wifi", Network.wifiEnabled ? "off" : "on"])
        }
    }

    // ---------- Redes cercanas ----------
    Column {
        visible: Network.wifiEnabled
        width: parent.width
        spacing: 2

        Repeater {
            model: root.networks.concat(root.fakeNetworks)

            delegate: Column {
                id: net
                required property var modelData
                readonly property bool isSelected: root.selected === net.modelData.ssid
                width: root.width
                spacing: 4

                Rectangle {
                    width: parent.width
                    height: 31
                    radius: Theme.radius.md
                    color: net.modelData.inUse || net.isSelected ? Theme.alpha(Theme.primary, 0.16)
                    : netHover.hovered ? Theme.alpha(Theme.primary, 0.08)
                    : "transparent"

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(root.signalGlyph(net.modelData.signal))
                            font.family: Theme.font.icons
                            font.pixelSize: 16
                            color: Theme.primary
                        }
                        RyuText {
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.width - 90
                            elide: Text.ElideRight
                            text: net.modelData.ssid + (net.modelData.inUse ? " · conectado" : "")
                            size: Theme.font.sm
                            color: Theme.surfaceText
                        }
                    }

                    Text {
                        visible: net.modelData.secure
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: String.fromCodePoint(0xF033E)       // candado
                        font.family: Theme.font.icons
                        font.pixelSize: 13
                        color: Theme.surfaceVariantText
                    }

                    HoverHandler { id: netHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            if (net.modelData.inUse || Network.wifiBusy) return;
                            Network.wifiStatus = "";
                            if (net.modelData.secure) {
                                root.selected = net.isSelected ? "" : net.modelData.ssid;
                            } else {
                                root.selected = "";
                                root.connectTo(net.modelData.ssid, "");
                            }
                        }
                    }
                }

                // Contraseña (solo en la red elegida)
                Row {
                    visible: net.isSelected
                    width: parent.width
                    spacing: 6
                    leftPadding: 10
                    rightPadding: 10

                    Rectangle {
                        width: parent.width - 20 - 6 - connectBtn.width
                        height: 30
                        radius: Theme.radius.md
                        color: Theme.alpha(Theme.shadow, 0.25)
                        border.width: 1
                        border.color: Theme.alpha(Theme.primary, 0.4)

                        TextInput {
                            id: pw
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 34
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            font.family: Theme.font.ui
                            font.pixelSize: Theme.font.sm
                            color: Theme.surfaceText
                            selectionColor: Theme.alpha(Theme.primary, 0.4)
                            clip: true
                            onAccepted: if (pw.text !== "" && !Network.wifiBusy) root.connectTo(net.modelData.ssid, pw.text)

                            Text {
                                visible: pw.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Contraseña"
                                font: pw.font
                                color: Theme.surfaceVariantText
                            }
                        }

                        // Ojo: mostrar / ocultar
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(root.showPassword ? 0xF0209 : 0xF0208)
                            font.family: Theme.font.icons
                            font.pixelSize: 16
                            color: eyeHover.hovered ? Theme.clockText : Theme.surfaceVariantText

                            HoverHandler { id: eyeHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: root.showPassword = !root.showPassword }
                        }
                    }

                    Rectangle {
                        id: connectBtn
                        width: connectText.implicitWidth + 24
                        height: 30
                        radius: Theme.radius.md
                        color: Theme.primary
                        opacity: Network.wifiBusy ? 0.6 : 1

                        RyuText {
                            id: connectText
                            anchors.centerIn: parent
                            text: "Conectar"
                            size: Theme.font.xs
                            weight: Theme.font.bold
                            color: Theme.primaryText
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: if (!Network.wifiBusy) root.connectTo(net.modelData.ssid, pw.text)
                        }
                    }
                }
            }
        }

        RyuText {
            visible: Network.wifiStatus !== ""
            leftPadding: 10
            text: Network.wifiStatus + (Network.wifiTarget !== "" ? " · " + Network.wifiTarget : "")
            size: Theme.font.xs
            color: Network.wifiStatus === "No se pudo conectar" ? Theme.error : Theme.secondary
        }
    }

    // ---------- Actualizar · Ajustes ----------
    Item {
        width: parent.width
        height: 26

        Rectangle {
            id: refreshBtn
            visible: Network.wifiEnabled
            readonly property bool busy: root.forceScan && scanProc.running
            width: refreshText.implicitWidth + 24
            height: 26
            radius: 13
            color: refreshHover.hovered ? Theme.alpha(Theme.primary, 0.2) : Theme.alpha(Theme.primary, 0.12)
            border.width: 1
            border.color: Theme.alpha(Theme.primary, 0.4)

            RyuText {
                id: refreshText
                anchors.centerIn: parent
                text: refreshBtn.busy ? "Buscando…" : "Actualizar"
                size: Theme.font.xs
                color: Theme.surfaceText
            }

            HoverHandler { id: refreshHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.refreshNetworks() }
        }

        RyuText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "Ajustes de red de KDE →"
            size: Theme.font.xs
            color: setHover.hovered ? Theme.clockText : Theme.primary

            HoverHandler { id: setHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: Apps.run(["kcmshell6", "kcm_networkmanagement"], "kcm_networkmanagement") }
        }
    }
}
