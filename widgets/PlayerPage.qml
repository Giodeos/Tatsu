import QtQuick
import Quickshell.Services.Mpris
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Contenido del reproductor (4.12)
//  Carátula · título y artista · aleatorio, anterior, pausa,
//  siguiente, repetir · avance con llama · volumen del
//  reproductor (vertical, a la derecha).
//  Lo que la app no permite se ve atenuado.
//  Clic en una zona libre → pinToggle() (dejar fijo).
//  Números: tiempos = NumStyle.detail · % volumen = compact.
// ============================================================

Item {
    id: root

    property bool open: false
    property bool pinned: false
    signal pinToggle()
    // Arrastrando una barra: el panel no se debe cerrar
    readonly property bool dragging: progressBar.pressed || volumeBar.pressed

    readonly property var player: Media.player
    readonly property bool has: root.player !== null
    readonly property bool canVolume: root.has && root.player.volumeSupported && root.player.canControl
    readonly property bool canShuffle: root.has && root.player.shuffleSupported && root.player.canControl
    readonly property bool canLoop: root.has && root.player.loopSupported && root.player.canControl
    readonly property real length: root.has && root.player.lengthSupported ? root.player.length : 0
    readonly property real position: root.has && root.player.positionSupported ? root.player.position : 0

    readonly property int coverSize: 104
    readonly property int infoWidth: 260
    readonly property int mainWidth: root.coverSize + Theme.spacing.lg + root.infoWidth

    implicitWidth: root.mainWidth + Theme.spacing.lg + 1 + Theme.spacing.sm + 40
    implicitHeight: root.coverSize + Theme.spacing.sm + 42

    function clock(s) {
        s = Math.max(0, Math.floor(s));
        const m = Math.floor(s / 60), r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    // La posición no avisa sola: se consulta mientras suena
    Timer {
        interval: 500
        repeat: true
        triggeredOnStart: true
        running: root.open && root.has && root.player.isPlaying
        onTriggered: root.player.positionChanged()
    }

    // ---------- Volumen mostrado solo al ajustarlo ----------
    property bool volumeTouched: false
    Timer {
        id: volumeHide
        interval: 1200
        onTriggered: root.volumeTouched = false
    }
    function setVolume(v) {
        if (!root.canVolume) return;
        root.player.volume = v;
        root.volumeTouched = true;
        volumeHide.restart();
    }

    // Zona libre: fijar / soltar
    MouseArea {
        anchors.fill: parent
        onClicked: root.pinToggle()
    }

    component Btn: Item {
        id: btn
        property int glyph: 0
        property bool usable: true
        property bool on: false
        property bool main: false
        signal tapped()

        width: btn.main ? 36 : 30
        height: 36
        opacity: btn.usable ? 1 : 0.3

        Rectangle {
            anchors.centerIn: parent
            width: btn.main ? 36 : 30
            height: width
            radius: width / 2
            color: btn.main ? Theme.primary
            : hover.hovered && btn.usable ? Theme.alpha(Theme.primary, 0.16)
            : "transparent"
        }

        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(btn.glyph)
            font.family: Theme.font.icons
            font.pixelSize: btn.main ? 22 : 20
            color: btn.main ? Theme.primaryText : btn.on ? Theme.primary : Theme.surfaceText
        }

        // Punto bajo aleatorio / repetir cuando están activos
        Rectangle {
            visible: btn.on
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: 4
            height: 4
            radius: 2
            color: Theme.primary
        }

        HoverHandler { id: hover; cursorShape: btn.usable ? Qt.PointingHandCursor : Qt.ArrowCursor }
        MouseArea {
            anchors.fill: parent
            onClicked: if (btn.usable) btn.tapped()
        }
    }

    // ---------- Carátula ----------
    Rectangle {
        id: cover
        width: root.coverSize
        height: root.coverSize
        radius: Theme.radius.md
        color: Theme.alpha(Theme.primary, 0.18)

        Text {
            anchors.centerIn: parent
            visible: art.status !== Image.Ready
            text: String.fromCodePoint(0xF0387)
            font.family: Theme.font.icons
            font.pixelSize: 40
            color: Theme.surfaceText
        }

        Image {
            id: art
            anchors.fill: parent
            source: root.has ? root.player.trackArtUrl : ""
            sourceSize.width: root.coverSize * 2
            sourceSize.height: root.coverSize * 2
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }

    // ---------- Título, artista y botones ----------
    Item {
        x: root.coverSize + Theme.spacing.lg
        width: root.infoWidth
        height: root.coverSize

        Column {
            width: parent.width
            spacing: 2

            RyuText {
                width: parent.width - (openButton.visible ? openButton.width + Theme.spacing.sm : 0)
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: !root.has ? "Nada sonando" : root.player.trackTitle || "Sin título"
                size: 17
                weight: Theme.font.medium
                color: Theme.surfaceText
            }
            RyuText {
                width: parent.width
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: !root.has ? "Abre Spotify u otra app de música"
                : [root.player.trackArtist, root.player.identity].filter(t => t).join(" · ")
                size: Theme.font.sm
                color: Theme.surfaceVariantText
            }
        }

        // Abrir Spotify (si no está abierto): en la línea del título,
        // a la derecha, donde termina la barra de avance
        Rectangle {
            id: openButton
            visible: Media.canLaunch || (Media.launching && !Media.spotifyRunning)
            anchors.right: parent.right
            y: 0
            width: openLabel.implicitWidth + 24
            height: 26
            radius: height / 2
            color: openHover.hovered && Media.canLaunch ? Theme.alpha(Theme.primary, 0.28) : Theme.alpha(Theme.primary, 0.16)
            border.width: 1
            border.color: Theme.alpha(Theme.primary, 0.5)
            opacity: Media.canLaunch ? 1 : 0.6

            RyuText {
                id: openLabel
                anchors.centerIn: parent
                text: Media.canLaunch ? String.fromCodePoint(0xF04C7) + "  Abrir Spotify" : "Abriendo…"
                size: Theme.font.sm
                color: Theme.primary
            }

            HoverHandler { id: openHover; cursorShape: Media.canLaunch ? Qt.PointingHandCursor : Qt.ArrowCursor }
            MouseArea {
                anchors.fill: parent
                onClicked: Media.launchSpotify()
            }
        }

        Row {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Theme.spacing.md

            Btn {
                glyph: 0xF049D
                usable: root.canShuffle
                on: root.canShuffle && root.player.shuffle
                onTapped: root.player.shuffle = !root.player.shuffle
            }
            Btn {
                glyph: 0xF04AE
                usable: root.has && root.player.canGoPrevious
                onTapped: root.player.previous()
            }
            Btn {
                main: true
                glyph: root.has && root.player.isPlaying ? 0xF03E4 : 0xF040A
                usable: root.has && root.player.canTogglePlaying
                onTapped: root.player.togglePlaying()
            }
            Btn {
                glyph: 0xF04AD
                usable: root.has && root.player.canGoNext
                onTapped: root.player.next()
            }
            // Repetir: no → lista → canción → no
            Btn {
                glyph: root.canLoop && root.player.loopState === MprisLoopState.Track ? 0xF0458 : 0xF0456
                usable: root.canLoop
                on: root.canLoop && root.player.loopState !== MprisLoopState.None
                onTapped: {
                    const s = root.player.loopState;
                    root.player.loopState = s === MprisLoopState.None ? MprisLoopState.Playlist
                    : s === MprisLoopState.Playlist ? MprisLoopState.Track
                    : MprisLoopState.None;
                }
            }
            // Mostrar / ocultar la ventana de Spotify
            Btn {
                glyph: 0xF04C7
                usable: Media.spotifyRunning
                onTapped: Media.toggleSpotifyWindow()
            }
        }
    }

    // ---------- Avance ----------
    // La barra va centrada en sus 24 px; los tiempos quedan debajo,
    // alineados con los extremos de la barra (padLow).
    Item {
        y: root.coverSize + Theme.spacing.sm
        width: root.mainWidth
        height: 42

        RyuLevelBar {
            id: progressBar
            width: parent.width
            height: 24
            wheelEnabled: false
            enabled: root.has && root.player.canSeek && root.length > 0
            opacity: enabled ? 1 : 0.4
            value: root.length > 0 ? root.position / root.length : 0
            // Salta a ese punto al soltar
            onCommitted: v => root.player.position = v * root.length
        }

        Text {
            y: 21
            x: progressBar.padLow
            text: root.clock(progressBar.pressed ? progressBar.shownValue * root.length : root.position)
            font.family: NumStyle.family
            font.pixelSize: NumStyle.detail.size
            font.weight: NumStyle.detail.weight
            color: Theme.surfaceVariantText
        }
        Text {
            y: 21
            x: parent.width - width - progressBar.padLow
            text: root.clock(root.length)
            font.family: NumStyle.family
            font.pixelSize: NumStyle.detail.size
            font.weight: NumStyle.detail.weight
            color: Theme.surfaceVariantText
        }
    }

    // ---------- Línea separadora ----------
    Rectangle {
        x: root.mainWidth + Theme.spacing.lg
        width: 1
        height: root.implicitHeight
        color: Theme.alpha(Theme.primary, 0.25)
    }

    // ---------- Volumen del reproductor ----------
    Item {
        x: root.implicitWidth - width
        width: 40
        height: root.implicitHeight
        opacity: root.canVolume ? 1 : 0.3
        enabled: root.canVolume

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: root.volumeTouched ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.anim.fast } }
            text: Math.round(volumeBar.shownValue * 100) + "%"
            font.family: NumStyle.family
            font.pixelSize: NumStyle.compact.size
            font.weight: NumStyle.compact.weight
            color: Theme.primary
        }

        RyuLevelBar {
            id: volumeBar
            vertical: true
            anchors.horizontalCenter: parent.horizontalCenter
            y: 16
            width: 32
            height: parent.height - 16 - 28
            value: root.canVolume ? Math.min(1, root.player.volume) : 0
            onDragged: v => root.setVolume(v)
            onCommitted: v => root.setVolume(v)
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            text: String.fromCodePoint(volumeBar.shownValue <= 0 ? 0xF0581 : 0xF057E)
            font.family: Theme.font.icons
            font.pixelSize: 20
            color: Theme.surfaceText
        }
    }
}
