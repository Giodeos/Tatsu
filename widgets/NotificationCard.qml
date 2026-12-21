pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Globo de notificación (4.17)
//  framed: true  → diseños flotantes (Nagare, Shima, Tama): fondo y borde
//                  propios; se forma con hexágonos desde la
//                  esquina de arriba a la derecha y se deshace
//                  igual al cerrarse.
//  framed: false → Ryūketsu: sin fondo (va dentro de la bolsa
//                  del marco); entra y sale estirándose.
//  · Dura Notifications.timeout (6 s). El tiempo se pausa con
//    el mouse encima o con paused. Las urgentes se quedan.
//  · Clic → acción principal de la app (si tiene) y se cierra.
//    Clic derecho o × → cerrar. Botones → acciones de la app.
//  · Urgente: borde (flotantes) o franja (Ryūketsu) en el
//    color de error de matugen.
//  · notif es "var" (4.20c): acepta una Notification real o un
//    objeto de ejemplo (vista previa de Ajustes > Textos).
// ============================================================

Item {
    id: root

    property var notif: null
    property bool framed: true
    property bool divider: false     // línea arriba (Ryūketsu)
    property bool paused: false
    property int gap: 0              // espacio debajo (flotantes)

    readonly property bool urgent: root.notif !== null && root.notif.urgency === NotificationUrgency.Critical
    readonly property int pad: Theme.spacing.md + 2
    readonly property int iconSize: 40
    readonly property int formDuration: 1200

    // ---------- Ciclo de vida ----------
    property real shown: 0           // alto (0 → 1)
    property real form: 0            // hexágonos (0 → 1)
    property real fade: 0
    property bool closing: false
    property bool byUser: false
    property real elapsed: 0
    property real arrived: 0
    property var pendingAction: null

    readonly property real reveal: Math.max(0, Math.min(1, (root.form - 0.35) / 0.45)) * root.fade
    readonly property real boxHeight: Math.round(content.implicitHeight + root.pad * 2 + (root.urgent ? 0 : 4))

    width: Notifications.cardWidth
    height: Math.round((root.boxHeight + root.gap) * root.shown)
    clip: true

    Component.onCompleted: {
        root.arrived = Date.now();
        openAnim.start();
    }

    ParallelAnimation {
        id: openAnim
        NumberAnimation { target: root; property: "shown"; from: root.framed ? 1 : 0; to: 1; duration: Theme.anim.normal; easing.type: Theme.anim.easing }
        NumberAnimation { target: root; property: "fade"; from: 0; to: 1; duration: Theme.anim.normal }
        NumberAnimation { target: root; property: "form"; from: 0; to: 1; duration: root.framed ? root.formDuration : 1 }
    }

    function close(user) {
        if (root.closing) return;
        root.closing = true;
        root.byUser = user;
        openAnim.stop();
        closeAnim.start();
    }

    SequentialAnimation {
        id: closeAnim
        NumberAnimation {
            target: root; property: "form"; to: 0
            duration: root.framed ? Math.max(1, Math.round(root.form * root.formDuration * 0.5)) : 1
        }
        ParallelAnimation {
            NumberAnimation { target: root; property: "fade"; to: 0; duration: Theme.anim.normal }
            NumberAnimation { target: root; property: "shown"; to: 0; duration: Theme.anim.normal; easing.type: Theme.anim.easing }
        }
        ScriptAction { script: root.finish() }
    }

    function finish() {
        const n = root.notif;
        if (!n) return;
        if (root.pendingAction) {
            const resident = n.resident;
            root.pendingAction.invoke();
            if (resident) n.dismiss();
        } else if (root.byUser) {
            n.dismiss();
        } else {
            Notifications.markUnread();
            n.expire();
        }
    }

    function defaultAction() {
        if (!root.notif) return null;
        const l = root.notif.actions;
        for (let i = 0; i < l.length; i++) {
            if (l[i].identifier === "default") return l[i];
        }
        return null;
    }

    function extraActions() {
        const out = [];
        if (!root.notif) return out;
        const l = root.notif.actions;
        for (let i = 0; i < l.length; i++) {
            if (l[i].identifier !== "default") out.push(l[i]);
        }
        return out;
    }

    // Si la app reemplaza la notificación, el tiempo vuelve a empezar
    Connections {
        target: root.notif
        function onSummaryChanged() { root.elapsed = 0; }
        function onBodyChanged() { root.elapsed = 0; }
    }

    readonly property bool guardian: root.notif ? root.notif.appName === "Ryu Guardián" : false
    readonly property int life: root.guardian ? 10000 : Notifications.timeout
    // ---------- Tiempo en pantalla ----------
    Timer {
        interval: 100
        repeat: true
        running: (!root.urgent || root.guardian) && !root.closing && !root.paused && !hover.hovered && root.form >= 1
        onTriggered: {
            root.elapsed += interval;
            if (root.elapsed >= root.life) root.close(false);
        }
    }

    // ---------- Globo ----------
    Item {
        id: box
        width: root.width
        height: root.boxHeight

        HoverHandler { id: hover }

        // Fondo y borde (solo flotantes)
        Rectangle {
            anchors.fill: parent
            visible: root.framed
            radius: Theme.radius.lg
            color: Theme.panelBackground
            border.width: Theme.borderWidth
            border.color: root.urgent ? Theme.error : Theme.barBorder
            opacity: root.reveal
        }

        // Línea divisoria (Ryūketsu)
        Rectangle {
            visible: root.divider && !root.framed
            x: root.pad
            width: parent.width - root.pad * 2
            height: 1
            color: Theme.alpha(Theme.outlineVariant, 0.8)
            opacity: root.reveal
        }

        // Franja de urgente (Ryūketsu)
        Rectangle {
            visible: !root.framed && root.urgent
            x: 2
            y: root.pad
            width: 3
            height: parent.height - root.pad * 2
            radius: 2
            color: Theme.error
            opacity: root.reveal
        }

        // Clic en el globo
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.LeftButton) {
                    const a = root.defaultAction();
                    if (a) root.pendingAction = a;
                    else if (root.notif) Notifications.openApp(root.notif.appName);
                }
                root.close(true);
            }
        }

        // ---------- Contenido ----------
        Item {
            id: content
            x: root.pad
            y: root.pad
            width: parent.width - root.pad * 2
            implicitHeight: Math.max(iconBox.height, textCol.implicitHeight)
            height: implicitHeight
            opacity: root.reveal

            // Ícono de la app o imagen de la notificación
            Item {
                id: iconBox
                width: root.iconSize
                height: root.iconSize

                readonly property bool hasImage: root.notif !== null && root.notif.image !== ""
                readonly property string appIcon: Notifications.iconSource(root.notif ? root.notif.appIcon : "")

                Rectangle {
                    anchors.fill: parent
                    visible: !iconBox.hasImage
                    radius: Theme.radius.md
                    color: Theme.primaryContainer
                }

                IconImage {
                    anchors.centerIn: parent
                    visible: !iconBox.hasImage && iconBox.appIcon !== ""
                    implicitSize: 26
                    source: iconBox.appIcon
                }

                Text {
                    anchors.centerIn: parent
                    visible: !iconBox.hasImage && iconBox.appIcon === ""
                    text: String.fromCodePoint(0xF009A)
                    font.family: Theme.font.icons
                    font.pixelSize: 22
                    color: Theme.primaryContainerText
                }

                ClippingRectangle {
                    anchors.fill: parent
                    visible: iconBox.hasImage
                    radius: Theme.radius.md
                    color: "transparent"

                    Image {
                        anchors.fill: parent
                        source: iconBox.hasImage ? root.notif.image : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: root.iconSize * 2
                        sourceSize.height: root.iconSize * 2
                        smooth: true
                    }
                }
            }

            // Textos y acciones
            Column {
                id: textCol
                x: iconBox.width + Theme.spacing.md
                width: content.width - x - closeBtn.width - Theme.spacing.xs
                spacing: 2

                RyuText {
                    width: parent.width
                    text: (root.notif && root.notif.appName !== "" ? root.notif.appName : "Aplicación")
                    + " · " + Notifications.timeText(root.arrived)
                    size: Theme.font.xs
                    color: Theme.outline
                    elide: Text.ElideRight
                }

                RyuText {
                    width: parent.width
                    text: root.notif ? root.notif.summary : ""
                    textFormat: Text.PlainText
                    size: Theme.font.md
                    weight: Theme.font.medium
                    color: Theme.surfaceText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                RyuText {
                    width: parent.width
                    visible: text !== ""
                    text: root.notif ? root.notif.body : ""
                    textFormat: Text.StyledText
                    size: Theme.font.sm
                    color: Theme.surfaceVariantText
                    linkColor: Theme.secondary
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }

                // Botones de acción de la app
                Flow {
                    width: parent.width
                    visible: actionsRep.count > 0
                    spacing: Theme.spacing.xs
                    topPadding: 6

                    Repeater {
                        id: actionsRep
                        model: root.extraActions()

                        Rectangle {
                            id: actBtn
                            required property var modelData

                            width: actLabel.implicitWidth + 20
                            height: 26
                            radius: Theme.radius.full
                            color: actMouse.containsMouse ? Theme.layer(Theme.surfaceContainerHigh, Theme.state.hover)
                            : Theme.surfaceContainerHigh
                            border.width: 1
                            border.color: Theme.alpha(Theme.primary, 0.5)

                            RyuText {
                                id: actLabel
                                anchors.centerIn: parent
                                text: actBtn.modelData.text
                                size: Theme.font.sm
                                color: Theme.primary
                            }

                            MouseArea {
                                id: actMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.pendingAction = actBtn.modelData;
                                    root.close(true);
                                }
                            }
                        }
                    }
                }
            }

            // Cerrar (×)
            Text {
                id: closeBtn
                anchors.right: parent.right
                anchors.top: parent.top
                text: String.fromCodePoint(0xF0156)
                font.family: Theme.font.icons
                font.pixelSize: 16
                color: closeMouse.containsMouse ? Theme.error : Theme.outline

                MouseArea {
                    id: closeMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.close(true)
                }
            }
        }

        // Línea de tiempo (se pausa con el mouse encima)
        Rectangle {
            visible: !root.urgent || root.guardian
            x: root.pad
            y: parent.height - 7
            width: parent.width - root.pad * 2
            height: 2
            radius: 1
            color: Theme.alpha(Theme.primary, 0.18)
            opacity: root.reveal

            Rectangle {
                height: parent.height
                radius: 1
                color: Theme.primary
                width: parent.width * Math.max(0, 1 - root.elapsed / root.life)
                Behavior on width {
                    NumberAnimation { duration: 100; easing.type: Easing.Linear }
                }
            }
        }

        // Hexágonos (solo flotantes)
        HexForm {
            anchors.fill: parent
            form: root.framed ? root.form : 1
        }
    }
}
