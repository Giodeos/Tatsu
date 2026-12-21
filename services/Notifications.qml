pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Services.SystemTray
import qs.theme

// ============================================================
//  Tatsu · Servicio de notificaciones (4.17)
//  Mientras Tatsu esté abierta, ella es el servidor de
//  notificaciones del escritorio (org.freedesktop.Notifications).
//  · popups: notificaciones en pantalla (globos).
//  · history: historial (lo abre la campana de la barra).
//  · dnd: No molestar → sin globos, salvo las urgentes;
//    todo queda en el historial.
//  · unread: hay notificaciones sin ver (punto en la campana).
//    Se borra al abrir el historial.
//  · Los globos salen solo en la pantalla principal (screenName).
//
//  Historial (igual que el calendario):
//    mouse sobre la campana o el historial → abierto
//    sale el mouse → se cierra a los 350 ms
//    clic en la campana → fijo hasta otro clic
//
//  Ícono en el historial: el de la app o, si la app lo manda
//  como imagen (notify-send -i, navegadores…), esa imagen,
//  siempre que sea un ícono del tema o un archivo (las imágenes
//  en memoria desaparecen al cerrarse la notificación).
// ============================================================

Singleton {
    id: root

    // ---------- Ajustes ----------
    readonly property int timeout: Theme.notifTimeout * 1000          // ms en pantalla (las urgentes se quedan)
    readonly property int cardWidth: 320
    readonly property string screenName: "DP-3"  // monitor KTC
    readonly property int historyMax: 50

    // ---------- Estado ----------
    property bool dnd: Theme.notifDnd
    property bool unread: false
    property var history: []

    readonly property var popups: server.trackedNotifications
    readonly property int popupCount: server.trackedNotifications.values.length

    // ---------- Historial: abrir y cerrar ----------
    property bool bellHovered: false
    property bool historyHovered: false
    property bool historyPinned: false
    property bool historyOpen: false

    readonly property bool historyWanted: root.bellHovered || root.historyHovered || root.historyPinned

    onHistoryWantedChanged: {
        if (root.historyWanted) {
            historyCloseTimer.stop();
            root.historyOpen = true;
            root.unread = false;
        } else {
            historyCloseTimer.restart();
        }
    }

    Timer {
        id: historyCloseTimer
        interval: 350
        onTriggered: root.historyOpen = false
    }

    // Clic en la campana: fija o suelta el historial
    function toggleHistory() {
        root.historyPinned = !root.historyPinned;
    }

    // Clic en una notificacion sin accion propia: abre la app (si es de actualizaciones)
    function openApp(appName) {
        const n = String(appName).toLowerCase();
        if (n.indexOf("update") < 0) return false;
        const list = SystemTray.items.values;
        for (let i = 0; i < list.length; i++) {
            const t = (list[i].id + " " + list[i].title + " " + String(list[i].icon)).toLowerCase();
            if (t.indexOf("update") >= 0) {
                list[i].activate();
                return true;
            }
        }
        return false;
    }

    // Lo que el usuario elige se recuerda al reiniciar. El Modo Gaming cambia
    // dnd por su cuenta y eso no se guarda.
    function setDnd(on) {
        root.dnd = on;
        Theme.setMany({ "notifications.dnd": on });
    }

    function toggleDnd() {
        root.setDnd(!root.dnd);
    }

    function clearHistory() {
        root.history = [];
        root.unread = false;
    }

    function removeHistory(index) {
        const list = root.history.slice();
        list.splice(index, 1);
        root.history = list;
    }

    // Pasó un globo sin que se abriera el historial
    function markUnread() {
        if (!root.historyOpen) root.unread = true;
    }

    // Reloj para los textos "hace 5 min"
    property real now: Date.now()
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.now = Date.now()
    }

    // ¿Es la pantalla donde salen los globos?
    // Si DP-3 no está conectada, se usa la primera pantalla.
    function isMainScreen(scr) {
        if (!scr) return false;
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i].name === root.screenName) return scr.name === root.screenName;
        }
        return list.length > 0 && scr.name === list[0].name;
    }

    // Ícono de la app: nombre del tema, ruta o imagen
    function iconSource(name) {
        if (!name || name === "") return "";
        if (name.startsWith("/")) return "file://" + name;
        if (name.startsWith("file://") || name.startsWith("image://")) return name;
        return Quickshell.iconPath(name, true);
    }

    // Ícono que se guarda en el historial
    function historyIcon(n) {
        if (n.appIcon !== "") return n.appIcon;
        const img = n.image;
        if (img.startsWith("image://icon/") || img.startsWith("/") || img.startsWith("file://")) return img;
        return "";
    }

    // "ahora" · "hace 5 min" · "09:47 p.m." · "Lun 30 Nov"
    function timeText(t) {
        const diff = Math.max(0, root.now - t);
        const min = Math.floor(diff / 60000);
        if (min < 1) return "ahora";
        if (min < 60) return "hace " + min + " min";
        const d = new Date(t);
        const today = new Date(root.now);
        if (d.toDateString() === today.toDateString()) {
            const h = d.getHours();
            const h12 = h % 12 === 0 ? 12 : h % 12;
            const mm = d.getMinutes();
            return (h12 < 10 ? "0" : "") + h12 + ":" + (mm < 10 ? "0" : "") + mm + (h < 12 ? " a.m." : " p.m.");
        }
        const days = ["Dom", "Lun", "Mar", "Mié", "Jue", "Vie", "Sáb"];
        const months = ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"];
        return days[d.getDay()] + " " + (d.getDate() < 10 ? "0" : "") + d.getDate() + " " + months[d.getMonth()];
    }

    function addHistory(n) {
        const entry = {
            appName: n.appName !== "" ? n.appName : "Aplicación",
            appIcon: root.historyIcon(n),
            summary: n.summary,
            body: n.body,
            urgent: n.urgency === NotificationUrgency.Critical,
            time: Date.now()
        };
        root.history = [entry].concat(root.history).slice(0, root.historyMax);
    }

    IpcHandler { target: "notifications"; function toggle(): void { root.toggleHistory(); } }

    // ---------- Servidor ----------
    NotificationServer {
        id: server
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            root.addHistory(n);
            const urgent = n.urgency === NotificationUrgency.Critical;
            if (root.dnd && !urgent) {
                root.markUnread();
                return;          // sin globo: solo historial
            }
            n.tracked = true;    // → globo en pantalla
        }
    }
}