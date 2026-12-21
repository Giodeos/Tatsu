pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Globos de notificación (diseños flotantes Nagare, Shima, Tama)
//  Capa transparente que ocupa el espacio libre de la pantalla
//  (KDE le descuenta la barra), igual que HoverPopup: su borde
//  del lado de la barra ES el borde de la barra, así que nunca
//  puede subirse sobre ella, en ninguna posición.
//  Esquina de arriba, separada bar.gap del borde y de la barra:
//    barra arriba, abajo o izquierda → arriba a la DERECHA
//    barra derecha                   → arriba a la IZQUIERDA
//  Arriba el historial (si está abierto) y debajo los globos.
//  Ambos se forman con hexágonos desde esa esquina.
//  Mouse sobre el historial → sigue abierto. Mientras se
//  deshace ya no atrapa el mouse (pasa a la barra).
// ============================================================

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    readonly property string pos: Theme.barPosition
    readonly property int gap: Theme.size.barGap
    readonly property int sep: Theme.spacing.sm          // entre historial y globos
    readonly property int cardW: Notifications.cardWidth

    // Lado de la columna: izquierda solo con la barra a la derecha
    readonly property bool onLeft: root.pos === "right"
    readonly property real colX: root.onLeft ? root.gap : root.width - root.gap - root.cardW

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    visible: Notifications.popupCount > 0 || Notifications.historyOpen || hist.form > 0

    // Historial: recibe el mouse solo mientras está abierto.
    // Globos: siempre (tienen botones).
    Item { id: noInput; width: 0; height: 0 }

    mask: Region {
        Region { item: Notifications.historyOpen ? histBox : noInput }
        Region { item: toasts }
    }

    WlrLayershell.namespace: "ryu-notifications"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Component.onDestruction: Notifications.historyHovered = false

    // ---------- Historial (arriba) ----------
    Item {
        id: hist

        property real form: 0
        readonly property int pad: Theme.spacing.md
        readonly property real reveal: Math.max(0, Math.min(1, (hist.form - 0.35) / 0.45))
        readonly property real fullHeight: histPage.implicitHeight + hist.pad * 2

        x: Math.round(root.colX)
        y: root.gap
        width: root.cardW
        height: hist.form > 0 ? Math.round(hist.fullHeight) : 0
        visible: hist.form > 0

        NumberAnimation {
            id: histAnim
            target: hist
            property: "form"
            easing.type: Easing.Linear
        }

        Connections {
            target: Notifications
            function onHistoryOpenChanged() {
                const open = Notifications.historyOpen;
                histAnim.stop();
                histAnim.to = open ? 1 : 0;
                histAnim.duration = Math.max(1, Math.round(Math.abs(histAnim.to - hist.form) * (open ? 1200 : 600)));
                histAnim.start();
            }
        }

        Item {
            id: histBox
            width: parent.width
            height: hist.fullHeight

            HoverHandler {
                onHoveredChanged: Notifications.historyHovered = hovered
            }

            Rectangle {
                anchors.fill: parent
                radius: Theme.radius.lg
                color: Theme.panelBackground
                border.width: Theme.borderWidth
                border.color: Theme.barBorder
                opacity: hist.reveal
            }

            NotificationHistory {
                id: histPage
                x: hist.pad
                y: hist.pad
                opacity: hist.reveal
            }

            // Onda desde la esquina de arriba (derecha o izquierda)
            HexForm {
                anchors.fill: parent
                form: hist.form
                ox: root.onLeft ? 0 : width
                oy: 0
            }
        }
    }

    // ---------- Globos (debajo del historial) ----------
    Column {
        id: toasts

        readonly property real space: hist.height > 0 ? root.sep : 0

        x: Math.round(root.colX)
        y: Math.round(hist.y + hist.height + toasts.space)
        width: root.cardW

        Repeater {
            model: Notifications.popups

            NotificationCard {
                required property var modelData
                notif: modelData
                framed: true
                gap: Theme.spacing.sm
            }
        }
    }
}