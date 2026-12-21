pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Historial de notificaciones (campana)
//  · Encabezado: "Notificaciones" + botón No molestar.
//  · Lista: las últimas 8 (× en cada fila la quita).
//  · Pie: "Borrar todo".
//  Compacto: ancho = globo − 2 × spacing.md.
//  No dibuja fondo: lo pone quien lo contiene (bolsa del
//  Ryūketsu o panel flotante).
// ============================================================

Column {
    id: root

    readonly property int maxRows: 8
    readonly property var rows: Notifications.history.slice(0, root.maxRows)

    width: Notifications.cardWidth - Theme.spacing.md * 2
    spacing: 2

    // ---------- Encabezado ----------
    Item {
        width: root.width
        height: 26

        RyuText {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: "Notificaciones"
            size: Theme.font.sm
            weight: Theme.font.medium
            color: Theme.surfaceText
        }

        // No molestar
        Rectangle {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: dndRow.implicitWidth + 16
            height: 22
            radius: Theme.radius.full
            color: Notifications.dnd ? Theme.primary
                 : dndMouse.containsMouse ? Theme.layer(Theme.surfaceContainerHigh, Theme.state.hover)
                 : "transparent"
            border.width: 1
            border.color: Notifications.dnd ? Theme.primary : Theme.outlineVariant

            Behavior on color {
                ColorAnimation { duration: Theme.anim.fast }
            }

            Row {
                id: dndRow
                anchors.centerIn: parent
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: String.fromCodePoint(0xF0594)
                    font.family: Theme.font.icons
                    font.pixelSize: 12
                    color: Notifications.dnd ? Theme.primaryText : Theme.surfaceVariantText
                }

                RyuText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "No molestar"
                    size: Theme.font.xs
                    color: Notifications.dnd ? Theme.primaryText : Theme.surfaceVariantText
                }
            }

            MouseArea {
                id: dndMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifications.toggleDnd()
            }
        }
    }

    // ---------- Sin notificaciones ----------
    RyuText {
        visible: Notifications.history.length === 0
        width: root.width
        height: 32
        verticalAlignment: Text.AlignVCenter
        horizontalAlignment: Text.AlignHCenter
        text: "Sin notificaciones"
        size: Theme.font.xs
        color: Theme.outline
    }

    // ---------- Lista ----------
    Repeater {
        model: root.rows

        Item {
            id: row
            required property var modelData
            required property int index

            width: root.width
            height: 42

            HoverHandler { id: rowHover }

            // Clic en la fila: abre la app (si es de actualizaciones)
            MouseArea {
                anchors.fill: parent
                cursorShape: String(row.modelData.appName).toLowerCase().indexOf("update") >= 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: Notifications.openApp(row.modelData.appName)
            }

            Rectangle {
                width: parent.width
                height: 1
                color: Theme.alpha(Theme.outlineVariant, 0.8)
            }

            // Franja de urgente
            Rectangle {
                visible: row.modelData.urgent
                x: 0
                y: 9
                width: 3
                height: parent.height - 18
                radius: 2
                color: Theme.error
            }

            // Ícono
            Item {
                id: rowIcon
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22

                readonly property string src: Notifications.iconSource(row.modelData.appIcon)

                IconImage {
                    anchors.fill: parent
                    visible: rowIcon.src !== ""
                    source: rowIcon.src
                }

                Text {
                    anchors.centerIn: parent
                    visible: rowIcon.src === ""
                    text: String.fromCodePoint(0xF009A)
                    font.family: Theme.font.icons
                    font.pixelSize: 17
                    color: Theme.primary
                }
            }

            // Textos
            Column {
                x: rowIcon.x + rowIcon.width + Theme.spacing.sm + 2
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 20
                spacing: 0

                RyuText {
                    width: parent.width
                    text: row.modelData.summary !== "" ? row.modelData.summary : row.modelData.appName
                    textFormat: Text.PlainText
                    size: Theme.font.sm
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                }

                RyuText {
                    width: parent.width
                    text: row.modelData.appName + " · " + Notifications.timeText(row.modelData.time)
                    size: Theme.font.xs
                    color: Theme.outline
                    elide: Text.ElideRight
                }
            }

            // Quitar del historial (×), visible al pasar el mouse
            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                opacity: rowHover.hovered ? 1 : 0
                text: String.fromCodePoint(0xF0156)
                font.family: Theme.font.icons
                font.pixelSize: 14
                color: rmMouse.containsMouse ? Theme.error : Theme.outline

                Behavior on opacity {
                    NumberAnimation { duration: Theme.anim.fast }
                }

                MouseArea {
                    id: rmMouse
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Notifications.removeHistory(row.index)
                }
            }
        }
    }

    // ---------- Pie ----------
    Item {
        visible: Notifications.history.length > 0
        width: root.width
        height: 24

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.alpha(Theme.outlineVariant, 0.8)
        }

        RyuText {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            visible: Notifications.history.length > root.maxRows
            text: "y " + (Notifications.history.length - root.maxRows) + " más"
            size: Theme.font.xs
            color: Theme.outline
        }

        RyuText {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "Borrar todo"
            size: Theme.font.xs
            color: clearMouse.containsMouse ? Theme.error : Theme.surfaceVariantText

            MouseArea {
                id: clearMouse
                anchors.fill: parent
                anchors.margins: -4
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Notifications.clearHistory()
            }
        }
    }
}