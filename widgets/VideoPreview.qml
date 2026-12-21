import QtQuick
import qs.services

// ============================================================
//  Tatsu · Vista previa de un video dentro del selector
//  Va encima de la miniatura. Solo carga el reproductor cuando
//  le toca moverse, tras una pausa corta para que no arranque
//  mientras se pasan fondos rápido.
// ============================================================

Item {
    id: root

    property string path: ""
    property bool playing: false
    readonly property bool wanted: root.playing && Wallpapers.isVideo(root.path)
    property bool ready: false

    function restart() {
        root.ready = false;
        if (root.wanted) delay.restart();
        else delay.stop();
    }

    onWantedChanged: root.restart()
    onPathChanged: root.restart()
    Component.onCompleted: root.restart()

    Timer {
        id: delay
        interval: 300
        onTriggered: root.ready = true
    }

    Loader {
        anchors.fill: parent
        active: root.ready && root.wanted
        // En archivo aparte: si faltara Qt Multimedia, solo falla la vista previa
        source: active ? "VideoSurface.qml" : ""
        onLoaded: item.url = Wallpapers.fileUrl(root.path)
    }
}
