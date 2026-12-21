import QtQuick
import QtMultimedia

// ============================================================
//  Tatsu · Reproductor mudo y en bucle (vista previa)
//  Sin salida de audio. Se ve solo cuando ya hay imagen, para
//  que no parpadee en negro sobre la miniatura.
// ============================================================

Item {
    id: root

    property url url

    MediaPlayer {
        id: player
        source: root.url
        videoOutput: output
        loops: MediaPlayer.Infinite
        onSourceChanged: if (player.source.toString() !== "") player.play()
    }

    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        opacity: player.position > 0 ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: 200 } }
    }
}
