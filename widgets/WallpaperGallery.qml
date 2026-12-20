pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.theme
import qs.services

// ============================================================
//  Ryu Shell · Diseño A · Galería
//  Una imagen grande y ancha en el centro; las demás a los
//  lados, verticales, giradas en perspectiva 3D (carrusel).
// ============================================================

Item {
    id: root

    property real u: 1
    // Tamaño de la imagen central (16:9)
    readonly property real cardW: Math.round(1280 * root.u)
    readonly property real cardH: Math.round(720 * root.u)

    // ---------- Forma del carrusel ----------
    // Por distancia al centro: 0 = central · 1, 2, 3 = laterales
    readonly property var widths: [1280, 400, 320, 250]
    readonly property var heights: [720, 556, 425, 320]
    readonly property var places: [0, 795, 1075, 1310]      // centro de cada una
    readonly property real tilt: 48                         // giro de las laterales

    // Valor intermedio mientras se desliza (medidas a 2560x1440)
    function blend(list, dist) {
        const d = Math.min(list.length - 1, dist);
        const i = Math.min(list.length - 2, Math.floor(d));
        return (list[i] + (list[i + 1] - list[i]) * (d - i)) * root.u;
    }

    readonly property int pool: 9           // tarjetas que se reutilizan
    readonly property real step: 1          // un paso = una imagen
    readonly property int count: Wallpapers.images.length

    property int target: 0          // imagen que va al centro
    property real position: 0       // posición actual (animada)
    property real intro: 0          // 0 = cerrada · 1 = abierta
    property real wheelRest: 0      // sobrante de la rueda o del touchpad
    property bool cursorVisible: false
    readonly property string centerPath: Wallpapers.images[root.target] ?? ""

    Behavior on position {
        id: glide
        NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
    }

    function goTo(index) {
        root.target = Math.max(0, Math.min(root.count - 1, index));
        root.position = root.target;
    }

    function scrollBy(amount) {
        root.wheelRest += amount;
        const whole = Math.trunc(root.wheelRest);
        if (whole === 0) return;
        root.wheelRest -= whole;
        root.goTo(root.target + whole);
    }

    // Solo hay una fila: subir pasa a la barra
    function moveRow(delta) {
        return delta > 0;
    }

    function activate() {
        if (root.centerPath !== "") Wallpapers.apply(root.centerPath);
    }

    function toggleFavorite() {
        Wallpapers.toggleFavorite(root.centerPath);
    }

    function toggleExcluded() {
        Wallpapers.toggleExcluded(root.centerPath);
    }

    // Se abre centrada en el fondo que está puesto
    function enter() {
        glide.enabled = false;
        root.goTo(Math.max(0, Wallpapers.images.indexOf(Wallpapers.current)));
        glide.enabled = true;
        root.wheelRest = 0;
        appear.stop();
        root.intro = 0;
        appear.to = 1;
        appear.duration = 500;
        appear.start();
    }

    function leave() {
        appear.stop();
        appear.to = 0;
        appear.duration = 280;
        appear.start();
    }

    NumberAnimation {
        id: appear
        target: root
        property: "intro"
        easing.type: Easing.OutCubic
    }

    Item {
        id: carousel
        width: root.cardW
        height: root.cardH
        anchors.centerIn: parent
        opacity: root.intro
        visible: root.intro > 0.01

        Repeater {
            model: root.pool

            Item {
                id: card

                required property int index

                // Imagen que le toca: la más cercana al centro de las suyas
                readonly property int at: card.index + root.pool * Math.round((root.position - card.index) / root.pool)
                readonly property real away: card.at - root.position
                readonly property real dist: Math.abs(card.away)
                readonly property string path: card.at >= 0 && card.at < root.count ? Wallpapers.images[card.at] ?? "" : ""
                readonly property bool middle: card.at === root.target
                readonly property bool hovered: mouse.containsMouse
                readonly property bool chosen: card.path !== "" && Wallpapers.current === card.path
                readonly property bool favorite: Wallpapers.favorites.indexOf(card.path) >= 0
                readonly property bool excluded: Wallpapers.excluded.indexOf(card.path) >= 0

                width: root.blend(root.widths, card.dist)
                height: root.blend(root.heights, card.dist)
                x: root.cardW / 2 - card.width / 2
                    + (card.away < 0 ? -1 : 1) * root.blend(root.places, card.dist) * (0.6 + 0.4 * root.intro)
                y: (root.cardH - card.height) / 2
                z: 10 - card.dist
                opacity: Math.max(0, Math.min(1, 3 - card.dist))
                visible: card.path !== "" && card.opacity > 0.01

                transform: Rotation {
                    origin.x: card.width / 2
                    origin.y: card.height / 2
                    axis { x: 0; y: 1; z: 0 }
                    angle: -Math.max(-1, Math.min(1, card.away)) * root.tilt
                }

                // Forma para redondear las esquinas
                Item {
                    id: cardMask
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true

                    Rectangle {
                        anchors.fill: parent
                        radius: Math.round(24 * root.u)
                        color: "black"
                    }
                }

                Item {
                    id: content
                    anchors.fill: parent
                    visible: false
                    layer.enabled: true
                    layer.smooth: true

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.surfaceContainerHigh
                    }

                    // La miniatura sale de inmediato
                    Image {
                        anchors.fill: parent
                        source: Wallpapers.imageUrl(card.path)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        retainWhileLoading: true
                        sourceSize.height: root.cardH
                        smooth: true
                    }

                    // En el centro, encima, la original para que se vea nítida
                    Image {
                        anchors.fill: parent
                        source: card.middle && card.path !== "" && !Wallpapers.isVideo(card.path)
                            ? Wallpapers.fileUrl(card.path) : ""
                        visible: status === Image.Ready
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.height: root.cardH
                        smooth: true
                    }

                    // Si es un video, el central se reproduce
                    VideoPreview {
                        anchors.fill: parent
                        path: card.path
                        playing: card.middle && root.visible && Wallpapers.shown
                    }

                    // Las laterales van algo más oscuras
                    Rectangle {
                        anchors.fill: parent
                        color: "black"
                        opacity: 0.35 * Math.min(1, card.dist)
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: content
                    opacity: card.excluded ? 0.7 : 1
                    maskEnabled: true
                    maskSource: cardMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1.0
                }

                Rectangle {
                    readonly property bool marked: card.chosen || card.hovered || (root.cursorVisible && card.middle)
                    anchors.fill: parent
                    radius: Math.round(24 * root.u)
                    color: "transparent"
                    antialiasing: true
                    border.width: marked ? Math.max(2, Math.round(5 * root.u)) : 1
                    border.color: marked ? Theme.primary : Theme.alpha(Theme.outline, 0.5)
                }

                // Fondo apagado para la rotación
                Text {
                    anchors.centerIn: parent
                    visible: card.excluded
                    text: ""
                    font.family: Theme.font.icons
                    font.pixelSize: Math.round(64 * root.u)
                    color: Theme.surfaceText
                }

                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) Wallpapers.toggleExcluded(card.path);
                        else if (card.middle) Wallpapers.apply(card.path);
                        else root.goTo(card.at);
                    }
                }

                VideoBadge {
                    path: card.path
                    width: Math.round(34 * root.u)
                    x: parent.width - width - Math.round(20 * root.u)
                    y: parent.height - height - Math.round(20 * root.u)
                }

                // Corazón: en la central, y en las favoritas
                Rectangle {
                    visible: card.favorite || card.middle
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - height - Math.round(24 * root.u)
                    width: Math.round(64 * root.u)
                    height: width
                    radius: width / 2
                    color: Theme.alpha(Theme.surfaceContainer, 0.82)

                    Text {
                        anchors.centerIn: parent
                        text: card.favorite ? "" : ""
                        font.family: Theme.font.icons
                        font.pixelSize: Math.round(30 * root.u)
                        color: card.favorite ? Theme.primary : Theme.surfaceText
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Wallpapers.toggleFavorite(card.path)
                    }
                }
            }
        }
    }

    // Nombre y posición
    Column {
        anchors.top: carousel.bottom
        anchors.topMargin: Math.round(22 * root.u)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Math.round(4 * root.u)
        opacity: root.intro
        visible: root.count > 0

        RyuText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.cardW
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideMiddle
            text: Wallpapers.nameOf(root.centerPath)
            size: Math.round(22 * root.u)
            color: Theme.clockText
        }

        RyuText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: (root.target + 1) + " / " + root.count
            size: Math.round(17 * root.u)
            color: Theme.clockText
            opacity: 0.7
        }
    }
}
