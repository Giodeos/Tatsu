import QtQuick
import Quickshell
import qs.theme
import qs.services

// Boton de configuracion de Tatsu para el dock (4.18).
// No es una app: abre y cierra el panel de configuracion (4.20), igual que el logo de la barra.
Item {
    id: btn

    required property var panel
    property real dockScale: 1.0

    readonly property real cell: (panel.cfgIconSize + 8) * dockScale

    width: cell
    height: cell

    Rectangle {
        anchors.fill: parent
        radius: 8 * btn.dockScale
        color: Theme.alpha(Theme.primary, mouse.containsMouse ? 0.18 : 0)
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    Image {
        anchors.centerIn: parent
        width: btn.panel.cfgIconSize * btn.dockScale * 0.9
        height: width
        source: "file://" + Quickshell.shellDir + "/assets/logo/ryu-logo.png"
        sourceSize.width: width * 3
        sourceSize.height: height * 3
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        scale: mouse.pressed ? 0.9 : (mouse.containsMouse ? 1.22 : 1.0)
        Behavior on scale { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (SettingsPanel.shown && SettingsPanel.section !== "dock") {
                SettingsPanel.section = "dock";
            } else {
                SettingsPanel.section = "dock";
                SettingsPanel.toggle(btn.QsWindow.window?.screen?.name ?? "");
            }
        }
    }
}
