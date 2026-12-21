import QtQuick
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Marca discreta para reconocer los videos
//  Círculo pequeño y translúcido con un triángulo. Cada diseño
//  lo ubica abajo a la derecha, dentro de su propio recorte.
// ============================================================

Rectangle {
    id: root

    property string path: ""

    visible: Wallpapers.isVideo(root.path)
    height: width
    radius: width / 2
    color: Qt.rgba(0, 0, 0, 0.42)

    Text {
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: Math.round(root.width * 0.04)
        text: ""
        font.family: Theme.font.icons
        font.pixelSize: Math.max(1, Math.round(root.width * 0.38))
        color: "white"
        opacity: 0.78
    }
}
