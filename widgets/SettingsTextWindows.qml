import QtQuick
import Quickshell.Services.Notifications
import qs.theme

// Ventanas en miniatura de la vista previa de Textos.
// Cada ventana lleva el widget real; se ven solas y cambian con el borrador.
// Para ajustar el tamano de todas: miniScale.
// Fila de arriba: Calendario, Sistema, Red y Sonido (las tres con la
//   altura del Calendario; llevan filas de ejemplo para llenar).
// Fila de abajo: Lanzador debajo del Calendario (mismo ancho, escalado
//   parejo) y a su derecha una columna con Reproductor, Bluetooth,
//   Notificacion y Volumen (todas con el ancho del Reproductor y los
//   espacios repartidos parejo a lo alto del Lanzador).
Column {
    id: root
    spacing: Theme.spacing.md

    // Escala comun de todas las ventanas (0.6 = 60 % del tamano real)
    readonly property real miniScale: 0.6
    // Ancho que da el menu del sistema a sus paginas
    readonly property int menuWidth: 358
    // Tamano real de la cuadricula del lanzador (tablero + buscador)
    readonly property int launcherWidth: 812
    readonly property int launcherHeight: 850

    // Ancho (sin margen) que llena una ventana de la columna del medio
    readonly property real colInner: playerWin.width / root.miniScale - 2 * Theme.spacing.lg

    // Espacio entre las 4 ventanas de la columna: se reparte parejo
    // para que la columna ocupe el alto del Lanzador.
    readonly property real colSum: playerWin.height + btWin.height + notifWin.height + volWin.height
    readonly property real colGap: Math.max(Theme.spacing.md, (lanzWin.height - root.colSum) / 3)

    // Notificacion de ejemplo (misma forma que una Notification de Quickshell)
    QtObject {
        id: sampleNotif
        property string appName: "Tatsu"
        property string appIcon: ""
        property string image: ""
        property string summary: "Así se ven las notificaciones"
        property string body: "Texto de <b>ejemplo</b> para probar la fuente, el tamaño y el espaciado."
        property int urgency: NotificationUrgency.Normal
        property bool resident: false
        property var actions: [
            { identifier: "default", text: "Abrir", invoke: function () {} },
            { identifier: "reply", text: "Responder", invoke: function () {} },
            { identifier: "later", text: "Más tarde", invoke: function () {} }
        ]
        function dismiss() {}
        function expire() {}
    }

    // ---------- Fila de arriba ----------
    Row {
        spacing: Theme.spacing.md

        SettingsMiniWindow {
            id: calWin
            title: "Calendario"
            zoom: root.miniScale
            CalendarPage { open: true }
        }

        SettingsMiniWindow {
            title: "Sistema"
            zoom: root.miniScale
            targetHeight: calWin.height
            SistemaPage {
                countsAsMenu: false
                width: root.menuWidth
                fakeApps: [
                    { name: "Firefox", cpu: "0,4%", ram: "412 MiB" },
                    { name: "Spotify", cpu: "0,3%", ram: "286 MiB" },
                    { name: "Discord", cpu: "0,2%", ram: "340 MiB" },
                    { name: "Steam", cpu: "0,2%", ram: "198 MiB" },
                    { name: "Dolphin", cpu: "0,1%", ram: "96 MiB" }
                ]
            }
        }

        SettingsMiniWindow {
            title: "Red"
            zoom: root.miniScale
            targetHeight: calWin.height
            RedPage {
                width: root.menuWidth
                fakeNetworks: [
                    { inUse: false, ssid: "CASA_PLUS", signal: 62, secure: true },
                    { inUse: false, ssid: "Familia-2G", signal: 48, secure: true },
                    { inUse: false, ssid: "Café Central", signal: 35, secure: false },
                    { inUse: false, ssid: "TIGO-4F2A", signal: 22, secure: true }
                ]
            }
        }

        SettingsMiniWindow {
            title: "Sonido"
            zoom: root.miniScale
            targetHeight: calWin.height
            SonidoPage {
                countsAsMenu: false
                width: root.menuWidth
                fakeSinks: [
                    { description: "Altavoces integrados" },
                    { description: "HDMI / DisplayPort 2" },
                    { description: "USB Audio #4" },
                    { description: "Auriculares Bluetooth" }
                ]
            }
        }
    }

    // ---------- Fila de abajo ----------
    Row {
        spacing: Theme.spacing.md

        // Lanzador: mismo ancho que el Calendario, escalado parejo
        // (la columna de la derecha queda alineada con Sistema)
        SettingsMiniWindow {
            id: lanzWin
            title: "Lanzador"
            zoom: calWin.width / (root.launcherWidth + 2 * Theme.spacing.lg)
            LauncherGrid {
                u: 1
                width: root.launcherWidth
                height: root.launcherHeight
            }
        }

        // Reproductor, Bluetooth, Notificacion y Volumen
        Column {
            spacing: root.colGap

            SettingsMiniWindow {
                id: playerWin
                title: "Reproductor"
                zoom: root.miniScale
                PlayerPage { open: true }
            }

            SettingsMiniWindow {
                id: btWin
                title: "Bluetooth"
                zoom: root.miniScale
                targetWidth: playerWin.width
                BluetoothPage { width: root.colInner }
            }

            SettingsMiniWindow {
                id: notifWin
                title: "Notificación"
                zoom: root.miniScale
                targetWidth: playerWin.width
                NotificationCard {
                    width: root.colInner
                    notif: sampleNotif
                    framed: true
                    paused: true
                }
            }

            SettingsMiniWindow {
                id: volWin
                title: "Volumen"
                zoom: root.miniScale
                targetWidth: playerWin.width
                OsdPage {
                    fakeBars: [
                        { icon: "spotify", value: 0.7 },
                        { icon: "youtube", value: 0.45 },
                        { icon: "opera", value: 0.6 },
                        { icon: "discord", value: 0.35 },
                        { icon: "steam", value: 0.8 }
                    ]
                }
            }
        }
    }
}
