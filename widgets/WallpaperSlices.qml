pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.theme
import qs.services

// ============================================================
//  Ryu Shell · Diseño D · Rodajas
//  Franjas inclinadas de borde a borde. La seleccionada se
//  ensancha y queda de frente; las demás, angostas y en
//  perspectiva 3D hacia adentro (como la Galería): el borde de
//  afuera más alto que el de adentro, cada vez más pequeñas,
//  sin perder la inclinación ni la separación. Las de los extremos
//  pasan por detrás del marco o de la barra.
// ============================================================

Item {
    id: root

    property real u: 1

    // ---------- Medidas (a 2560x1440) ----------
    readonly property real sliceH: Math.round(760 * root.u)
    readonly property real slant: Math.round(150 * root.u)       // la parte de abajo se corre a la derecha
    readonly property real gap: Math.round(14 * root.u)
    // Por distancia a la seleccionada: 0 = ancha · 1, 2, 3… = angostas
    readonly property var widths: [900, 250, 215, 195, 185, 180]
    // Recorte arriba y abajo de una franja a distancia d de la seleccionada:
    // borde de adentro (near) más recortado que el de afuera (far) → mira hacia el centro
    function cutNear(d) {
        const k = Math.min(1, d);
        return root.sliceH * (0.13 * k + 0.045 * Math.max(0, Math.min(4, d - 1)));
    }
    function cutFar(d) {
        const k = Math.min(1, d);
        return root.sliceH * (0.03 * k + 0.045 * Math.max(0, Math.min(4, d - 1)));
    }

    // Centro de cada franja, sumando los anchos desde la seleccionada
    readonly property var places: {
        const list = [0];
        let x = root.widths[0] / 2;
        for (let i = 1; i < root.widths.length; i++) {
            list.push(x + 14 + root.widths[i] / 2);
            x += 14 + root.widths[i];
        }
        return list;
    }

    // Valor intermedio mientras se desliza (más allá de la lista sigue derecho)
    function blend(list, dist) {
        const last = list.length - 1;
        if (dist >= last) return (list[last] + (dist - last) * (list[last] - list[last - 1])) * root.u;
        const i = Math.floor(dist);
        return (list[i] + (list[i + 1] - list[i]) * (dist - i)) * root.u;
    }

    readonly property int pool: 15
    readonly property real step: 1
    readonly property int count: Wallpapers.images.length

    property int target: 0
    property real position: 0
    property real intro: 0
    property real wheelRest: 0
    property bool cursorVisible: false
    readonly property string centerPath: Wallpapers.images[root.target] ?? ""

    Behavior on position {
        id: glide
        NumberAnimation { duration: 460; easing.type: Easing.OutCubic }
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
        appear.duration = 650;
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

    // ---------- Recorte: pasan por detrás del marco o de la barra ----------
    function edgeFor(side) {
        const marco = Theme.barDesign === "ryuketsu";
        const barHere = Theme.barVertical && Theme.barPosition === side;
        if (marco) return (barHere ? Theme.size.barHeight : Theme.size.frame) + Theme.borderWidth;
        return barHere ? Theme.size.barHeight + Theme.size.barGap + Theme.size.frame : 0;
    }
    readonly property real edgeLeft: root.edgeFor("left")
    readonly property real edgeRight: root.edgeFor("right")

    Item {
        id: clipZone
        x: root.edgeLeft
        width: root.width - root.edgeLeft - root.edgeRight
        height: root.height
        clip: true
        opacity: root.intro
        visible: root.intro > 0.01

        Item {
            id: stage
            x: -root.edgeLeft
            width: root.width
            height: root.height

            Repeater {
                model: root.pool

                Item {
                    id: slice

                    required property int index

                    // Imagen que le toca: la más cercana a la seleccionada de las suyas
                    readonly property int at: slice.index + root.pool * Math.round((root.position - slice.index) / root.pool)
                    readonly property real away: slice.at - root.position
                    readonly property real dist: Math.abs(slice.away)
                    readonly property real side: Math.max(-1, Math.min(1, slice.away))
                    readonly property string path: slice.at >= 0 && slice.at < root.count ? Wallpapers.images[slice.at] ?? "" : ""
                    readonly property bool middle: slice.at === root.target
                    readonly property bool hovered: mouse.containsMouse
                    readonly property bool chosen: slice.path !== "" && Wallpapers.current === slice.path
                    readonly property bool favorite: Wallpapers.favorites.indexOf(slice.path) >= 0
                    readonly property bool excluded: Wallpapers.excluded.indexOf(slice.path) >= 0
                    readonly property real faceW: root.blend(root.widths, slice.dist)

                    // Ancho total del paralelogramo (cara + inclinación)
                    width: slice.faceW + root.slant
                    height: root.sliceH
                    x: stage.width / 2 - slice.width / 2
                        + (slice.away < 0 ? -1 : 1) * root.blend(root.places, slice.dist) * (0.7 + 0.3 * root.intro)
                    y: (stage.height - slice.height) / 2
                    z: 20 - slice.dist
                    visible: slice.path !== ""

                    // Perspectiva: borde cercano a la seleccionada (más corto) y el lejano (más alto)
                    readonly property real nearCut: root.cutNear(slice.dist)
                    readonly property real farCut: root.cutFar(slice.dist)
                    readonly property real cutL: slice.away < 0 ? slice.farCut : slice.nearCut
                    readonly property real cutR: slice.away < 0 ? slice.nearCut : slice.farCut

                    // Recorte a una posición de la cara (0 = izquierda · faceW = derecha)
                    function cutAt(across) {
                        return slice.cutL + (slice.cutR - slice.cutL) * across / slice.faceW;
                    }

                    // Corrimiento de la inclinación a una altura (igual en todas: bordes paralelos)
                    function shiftAt(y) {
                        return root.slant * y / slice.height;
                    }

                    // Forma inclinada (arriba a la izquierda), recortada arriba y abajo
                    readonly property string outline: {
                        const H = slice.height, W = slice.faceW;
                        const n = v => v.toFixed(2);
                        return "M" + n(slice.shiftAt(slice.cutL)) + "," + n(slice.cutL)
                            + " L" + n(W + slice.shiftAt(slice.cutR)) + "," + n(slice.cutR)
                            + " L" + n(W + slice.shiftAt(H - slice.cutR)) + "," + n(H - slice.cutR)
                            + " L" + n(slice.shiftAt(H - slice.cutL)) + "," + n(H - slice.cutL) + " Z";
                    }

                    Item {
                        id: mask
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true

                        Shape {
                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                strokeWidth: -1
                                fillColor: "black"
                                PathSvg { path: slice.outline }
                            }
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

                        Image {
                            anchors.fill: parent
                            source: Wallpapers.imageUrl(slice.path)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            retainWhileLoading: true
                            sourceSize.height: root.sliceH
                            smooth: true
                        }

                        // Si es un video, la seleccionada se reproduce
                        VideoPreview {
                            anchors.fill: parent
                            path: slice.path
                            playing: slice.middle && root.visible && Wallpapers.shown
                        }

                        // Las angostas, algo más oscuras
                        Rectangle {
                            anchors.fill: parent
                            color: "black"
                            opacity: 0.4 * Math.min(1, slice.dist)
                        }
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: content
                        opacity: slice.excluded ? 0.7 : 1
                        maskEnabled: true
                        maskSource: mask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }

                    // Borde
                    Shape {
                        readonly property bool marked: slice.chosen || slice.hovered || (root.cursorVisible && slice.middle)
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: parent.marked ? Theme.primary : Theme.alpha(Theme.outline, 0.5)
                            strokeWidth: parent.marked ? Math.max(2, 5 * root.u) : 1
                            fillColor: "transparent"
                            PathSvg { path: slice.outline }
                        }
                    }

                    // Fondo apagado para la rotación
                    Text {
                        anchors.centerIn: parent
                        visible: slice.excluded
                        text: ""
                        font.family: Theme.font.icons
                        font.pixelSize: Math.round(60 * root.u)
                        color: Theme.surfaceText
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        // Solo dentro de la franja inclinada
                        containmentMask: QtObject {
                            function contains(point: point): bool {
                                const shift = slice.shiftAt(point.y);
                                if (point.x < shift || point.x > shift + slice.faceW) return false;
                                const cut = slice.cutL + (slice.cutR - slice.cutL) * (point.x - shift) / slice.faceW;
                                return point.y >= cut && point.y <= slice.height - cut;
                            }
                        }
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) Wallpapers.toggleExcluded(slice.path);
                            else if (slice.middle) Wallpapers.apply(slice.path);
                            else root.goTo(slice.at);
                        }
                    }

                    // Marca de video: abajo a la derecha, dentro de la franja
                    VideoBadge {
                        readonly property real margin: Math.round(16 * root.u)
                        path: slice.path
                        width: Math.round(30 * root.u)
                        y: slice.height - height - margin
                            - Math.max(slice.cutAt(slice.faceW - margin - width), slice.cutAt(slice.faceW - margin))
                        x: slice.shiftAt(y) + slice.faceW - width - margin
                    }

                    // Corazón: en la seleccionada, y en las favoritas
                    Rectangle {
                        visible: slice.favorite || slice.middle
                        x: slice.shiftAt(y + height / 2) + slice.faceW / 2 - width / 2
                        y: slice.height - height - Math.round(30 * root.u)
                            - Math.max(slice.cutAt((slice.faceW - width) / 2), slice.cutAt((slice.faceW + width) / 2))
                        width: Math.round(64 * root.u)
                        height: width
                        radius: width / 2
                        color: Theme.alpha(Theme.surfaceContainer, 0.82)

                        Text {
                            anchors.centerIn: parent
                            text: slice.favorite ? "" : ""
                            font.family: Theme.font.icons
                            font.pixelSize: Math.round(30 * root.u)
                            color: slice.favorite ? Theme.primary : Theme.surfaceText
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Wallpapers.toggleFavorite(slice.path)
                        }
                    }
                }
            }
        }
    }

    // Nombre y posición
    Column {
        y: (root.height + root.sliceH) / 2 + Math.round(22 * root.u)
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Math.round(4 * root.u)
        opacity: root.intro
        visible: root.count > 0

        RyuText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.widths[0] * root.u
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
