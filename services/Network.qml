pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Estado de la red (NetworkManager)
//  Cable y Wi-Fi: conectado o no, nombre de la conexión y si
//  el Wi-Fi está encendido. Usa nmcli, que ya trae KDE.
//  No consulta a cada rato: "nmcli monitor" avisa cuando algo
//  cambia y entonces se vuelve a leer el estado.
//
//  connectWifi(ssid, clave): conecta a una red Wi-Fi.
//    · Revisa el estado cada segundo: si la clave no sirve
//      (need-auth / failed) corta en pocos segundos.
//    · Si falla y la red era nueva, borra su registro.
//    · Vive aquí (no en la pestaña), así termina aunque se
//      cierre el menú.
//    wifiBusy / wifiStatus / wifiTarget dicen cómo va.
// ============================================================

Singleton {
    id: root

    // ---------- Estado ----------
    property bool wiredConnected: false
    property string wiredName: ""
    property bool wifiConnected: false
    property string wifiName: ""
    property bool wifiEnabled: false
    readonly property bool online: root.wiredConnected || root.wifiConnected

    // ---------- Conexión Wi-Fi en curso ----------
    property bool wifiBusy: false
    property string wifiStatus: ""      // "", "Conectando…", "Conectado", "No se pudo conectar"
    property string wifiTarget: ""      // SSID que se está conectando

    // Pide una lectura (agrupa varios avisos seguidos en uno)
    function refresh() {
        debounce.restart();
    }

    Timer {
        id: debounce
        interval: 300
        onTriggered: query.running = true
    }

    // Lee el estado de los dispositivos y del Wi-Fi
    Process {
        id: query
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION device; echo \"RADIO:$(nmcli radio wifi)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                let wired = false, wiredName = "";
                let wifi = false, wifiName = "";
                let radio = false;
                const lines = this.text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i];
                    if (line.startsWith("RADIO:")) {
                        radio = line.slice(6).trim() === "enabled";
                        continue;
                    }
                    const parts = line.split(":");
                    const type = parts[0];
                    const state = parts[1];
                    const name = parts.slice(2).join(":").replace(/\\/g, "");
                    if (state !== "connected") continue;
                    if (type === "ethernet") { wired = true; wiredName = name; }
                    else if (type === "wifi") { wifi = true; wifiName = name; }
                }
                root.wiredConnected = wired;
                root.wiredName = wiredName;
                root.wifiConnected = wifi;
                root.wifiName = wifiName;
                root.wifiEnabled = radio;
            }
        }
    }

    // Escucha los cambios de NetworkManager
    Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "nmcli", "monitor"]
        stdout: SplitParser {
            onRead: root.refresh()
        }
    }

    // ---------- Conectar a Wi-Fi ----------
    // El SSID y la clave van como argumentos ($1, $2), nunca dentro del texto del comando.
    readonly property string connectScript: '
ssid="$1"; pw="$2"
dev=$(nmcli -t -f DEVICE,TYPE device | awk -F: \'$2=="wifi"{print $1; exit}\')
[ -z "$dev" ] && exit 1
existed=0
nmcli -t -f NAME connection show | grep -Fxq -- "$ssid" && existed=1
if [ -n "$pw" ]; then
    nmcli --wait 25 device wifi connect "$ssid" password "$pw" >/dev/null 2>&1 &
else
    nmcli --wait 25 device wifi connect "$ssid" >/dev/null 2>&1 &
fi
job=$!
sleep 2
rc=1; i=0
while [ $i -lt 25 ]; do
    st=$(nmcli -g GENERAL.STATE device show "$dev" 2>/dev/null | cut -d" " -f1)
    con=$(nmcli -g GENERAL.CONNECTION device show "$dev" 2>/dev/null)
    if [ "$st" = "100" ] && [ "$con" = "$ssid" ]; then rc=0; break; fi
    if [ "$st" = "60" ] || [ "$st" = "120" ]; then rc=1; break; fi
    if ! kill -0 $job 2>/dev/null; then wait $job; rc=$?; break; fi
    sleep 1; i=$((i+1))
done
if [ $rc -ne 0 ]; then
    kill $job 2>/dev/null
    nmcli device disconnect "$dev" >/dev/null 2>&1
    [ $existed -eq 0 ] && nmcli connection delete id "$ssid" >/dev/null 2>&1
fi
exit $rc
'

    Process {
        id: connectProc
        onExited: (code, status) => {
            root.wifiBusy = false;
            root.wifiStatus = code === 0 ? "Conectado" : "No se pudo conectar";
            root.refresh();
        }
    }

    function connectWifi(ssid, password) {
        if (root.wifiBusy) return;
        root.wifiBusy = true;
        root.wifiTarget = ssid;
        root.wifiStatus = "Conectando…";
        connectProc.command = ["sh", "-c", root.connectScript, "sh", ssid, password];
        connectProc.running = true;
    }

    Component.onCompleted: root.refresh()
}