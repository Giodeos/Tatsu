pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Diseño C · Hachinosu
//  Efecto barril (esfera): el centro grande y alto, las
//  columnas laterales más pequeñas y juntas. Columnas de 3 y 4
//  que se desplazan con la rueda o las flechas; entran y salen
//  por los lados pasando por detrás del marco o de la barra;
//  al abrir brotan del centro.
// ============================================================

Item {
    id: root

    // Medidas proporcionales a la pantalla (tamaño del CENTRO)
    property real u: 1
    readonly property real hexW: Math.round(390 * root.u)
    readonly property real hexH: Math.round(root.hexW * 0.866)
    readonly property real gap: Math.round(12 * root.u)
    readonly property real step: Math.round(root.hexW * 0.75 + root.gap)
    readonly property real pitch: root.hexH + root.gap

    // ---------- Fuerza del efecto ----------
    readonly property real barrel: 0.55     // cuánto se encoge el borde (0 = plano)
    readonly property real spread: 1.10     // aire horizontal para que no se monten
    readonly property real trim: 0.92       // tamaño de cada hexágono en su espacio

    // Las columnas se alternan: 3, 4, 3, 4… (7 imágenes por par)
    readonly property int columns: {
        const n = Wallpapers.images.length;
        const rest = n % 7;
        return Math.floor(n / 7) * 2 + (rest === 0 ? 0 : rest <= 3 ? 1 : 2);
    }
    // Columnas a cada lado de la del centro
    readonly property int half: Math.max(1, Math.round((root.width / 2 - root.hexW * (1 - root.barrel) / 2)
        / (root.spread * root.step * (1 - root.barrel / 3))))
    readonly property int visibleColumns: Math.max(1, Math.min(root.columns, 2 * root.half + 1))
    readonly property real zoneW: (root.visibleColumns - 1) * root.step + root.hexW

    height: 4 * root.pitch

    // Ryūketsu: los hexágonos pasan justo por detrás de su línea de color.
    // Barras flotantes a un lado: pasan por detrás de la barra.
    function edgeFor(side) {
        const marco = Theme.barDesign === "ryuketsu";
        const barHere = Theme.barVertical && Theme.barPosition === side;
        if (marco) return (barHere ? Theme.size.barHeight : Theme.size.frame) + Theme.borderWidth;
        return barHere ? Theme.size.barHeight + Theme.size.barGap + Theme.size.frame : 0;
    }
    readonly property real edgeLeft: root.edgeFor("left")
    readonly property real edgeRight: root.edgeFor("right")

    // ---------- Cursor de teclado ----------
    property bool cursorVisible: false
    property int cursorRow: 0
    // Columna que está en el centro y cuántas imágenes tiene
    readonly property int centerIndex: Math.max(0, Math.min(root.columns - 1,
        Math.round(root.target / root.step + (root.visibleColumns - 1) / 2)))
    readonly property int centerFirst: Math.floor(root.centerIndex / 2) * 7 + (root.centerIndex % 2) * 3
    readonly property int centerRows: Math.max(1, Math.min(root.centerIndex % 2 === 0 ? 3 : 4, Wallpapers.images.length - root.centerFirst))
    onCenterRowsChanged: root.cursorRow = Math.min(root.cursorRow, root.centerRows - 1)

    // Video que se reproduce: el del ratón; si no, el del teclado; si no, el del centro
    property string hoveredPath: ""
    readonly property string previewPath: root.hoveredPath !== "" ? root.hoveredPath
        : Wallpapers.images[root.centerFirst + (root.cursorVisible ? root.cursorRow : Math.floor((root.centerRows - 1) / 2))] ?? ""

    // Devuelve false si ya está en la fila de arriba (para pasar a la barra)
    function moveRow(delta) {
        const next = root.cursorRow + delta;
        if (next < 0) return false;
        root.cursorRow = Math.min(root.centerRows - 1, next);
        return true;
    }

    function activate() {
        const path = Wallpapers.images[root.centerFirst + root.cursorRow];
        if (path) Wallpapers.apply(path);
    }

    function toggleFavorite() {
        Wallpapers.toggleFavorite(Wallpapers.images[root.centerFirst + root.cursorRow] ?? "");
    }

    function toggleExcluded() {
        Wallpapers.toggleExcluded(Wallpapers.images[root.centerFirst + root.cursorRow] ?? "");
    }

    property real offset: 0     // desplazamiento actual
    property real target: 0     // hacia dónde va
    property real intro: 0      // 0 = cerrada · 1 = abierta

    // Se mueve de a columnas completas
    // Cualquier columna puede llegar al centro, también las de los extremos
    function scrollBy(amount) {
        const mid = (root.visibleColumns - 1) / 2;
        const low = -Math.ceil(mid) * root.step;
        const high = Math.max(low, (root.columns - 1 - Math.floor(mid)) * root.step);
        const wanted = Math.round((root.target + amount) / root.step) * root.step;
        root.target = Math.max(low, Math.min(high, wanted));
        glide.to = root.target;
        glide.restart();
    }

    function enter() {
        glide.stop();
        root.target = 0;
        root.offset = 0;
        appear.stop();
        root.intro = 0;
        appear.to = 1;
        appear.duration = 750;
        appear.start();
    }

    function leave() {
        appear.stop();
        appear.to = 0;
        appear.duration = 280;
        appear.start();
    }

    // Rebote suave al brotar
    function pop(t) {
        return 1 + 2.7 * Math.pow(t - 1, 3) + 1.7 * Math.pow(t - 1, 2);
    }

    NumberAnimation {
        id: glide
        target: root
        property: "offset"
        duration: 520
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: appear
        target: root
        property: "intro"
    }

    // Forma común para recortar las imágenes
    Item {
        id: hexMask
        width: root.hexW
        height: root.hexH
        visible: false
        layer.enabled: true

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: -1
                fillColor: "black"
                startX: 0
                startY: root.hexH / 2
                PathLine { x: root.hexW / 4; y: 0 }
                PathLine { x: root.hexW * 3 / 4; y: 0 }
                PathLine { x: root.hexW; y: root.hexH / 2 }
                PathLine { x: root.hexW * 3 / 4; y: root.hexH }
                PathLine { x: root.hexW / 4; y: root.hexH }
                PathLine { x: 0; y: root.hexH / 2 }
            }
        }
    }

    // Recorte lateral (arriba y abajo hay margen para el aumento al pasar el ratón)
    Item {
        id: sideClip
        x: root.edgeLeft
        y: -root.pitch
        width: root.width - root.edgeLeft - root.edgeRight
        height: root.height + 2 * root.pitch
        clip: true

    Item {
        x: -root.edgeLeft
        y: root.pitch
        width: root.width
        height: root.height

    ListView {
        id: view
        anchors.verticalCenter: parent.verticalCenter
        // Margen a cada lado para ver entrar y salir
        width: root.zoneW + 4 * root.step
        x: (root.width - width) / 2
        leftMargin: 2 * root.step
        rightMargin: 2 * root.step
        contentX: root.offset - 2 * root.step
        height: parent.height
        orientation: ListView.Horizontal
        interactive: false
        model: root.columns
        cacheBuffer: Math.round(root.step * 6)

        delegate: Item {
            id: column

            required property int index

            width: root.step
            height: view.height

            // Posición en pantalla, contada en columnas
            readonly property real slot: (column.x - root.offset) / root.step
            // 1 = dentro de la zona · 0 = una columna más allá
            readonly property real inside: Math.max(0, 1 - Math.max(0, -column.slot, column.slot - (root.visibleColumns - 1)))

            // Distancia a la columna central y tamaño que le toca
            readonly property real away: column.slot - (root.visibleColumns - 1) / 2
            readonly property real limited: Math.max(-root.half, Math.min(root.half, column.away))
            readonly property real beyond: column.away - column.limited     // columnas más allá del borde
            readonly property real size: 1 - root.barrel * Math.pow(column.limited / root.half, 2)
            // Dónde queda su centro (las laterales se juntan); más allá del
            // borde siguen derecho hacia afuera y pasan por detrás del marco
            readonly property real centerX: root.spread * root.step
                * (column.limited - root.barrel * Math.pow(column.limited, 3) / (3 * root.half * root.half)
                   + column.beyond * (1 - root.barrel))

            readonly property int count: column.index % 2 === 0 ? 3 : 4
            readonly property int first: Math.floor(column.index / 2) * 7 + (column.index % 2) * 3

            z: column.size

            Repeater {
                model: Math.max(0, Math.min(column.count, Wallpapers.images.length - column.first))

                Item {
                    id: cell

                    required property int index

                    readonly property string path: Wallpapers.images[column.first + cell.index] ?? ""
                    readonly property bool hovered: mouse.containsMouse
                    readonly property bool chosen: Wallpapers.current === cell.path
                    readonly property bool favorite: Wallpapers.favorites.indexOf(cell.path) >= 0
                    // Zona del corazón (abajo, al centro)
                    readonly property real heartSize: Math.round(54 * root.u)
                    readonly property real heartX: root.hexW / 2 - cell.heartSize / 2
                    readonly property real heartY: root.hexH * 0.80 - cell.heartSize / 2
                    readonly property bool excluded: Wallpapers.excluded.indexOf(cell.path) >= 0

                    // Al abrir, primero el centro y luego hacia los lados
                    readonly property real delay: Math.min(0.48, Math.abs(column.slot - (root.visibleColumns - 1) / 2) / root.visibleColumns * 0.9) + cell.index * 0.03
                    readonly property real t: Math.max(0, Math.min(1, (root.intro - cell.delay) / 0.45))
                    readonly property bool focused: root.cursorVisible && column.index === root.centerIndex && cell.index === root.cursorRow
                    property real lift: cell.hovered || cell.focused ? 1.07 : 1

                    onHoveredChanged: {
                        if (cell.hovered) root.hoveredPath = cell.path;
                        else if (root.hoveredPath === cell.path) root.hoveredPath = "";
                    }

                    width: root.hexW
                    height: root.hexH
                    x: column.centerX - column.away * root.step
                    // Cada columna se centra en alto
                    y: root.height / 2 - root.hexH / 2
                        + (cell.index - (column.count - 1) / 2) * root.pitch * column.size
                    z: cell.hovered || cell.focused ? 1 : 0
                    scale: cell.lift * column.size * root.trim * root.pop(cell.t)
                    opacity: Math.min(1, cell.t * 2)
                    visible: cell.opacity > 0.01

                    Behavior on lift { NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing } }

                    Item {
                        id: content
                        anchors.fill: parent
                        visible: false
                        layer.enabled: true

                        Rectangle {
                            anchors.fill: parent
                            color: Theme.surfaceContainerHigh
                        }

                        Image {
                            anchors.fill: parent
                            source: Wallpapers.imageUrl(cell.path)
                            retainWhileLoading: true
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.height: Math.round(root.hexH * 1.2)
                            smooth: true
                        }

                        VideoPreview {
                            anchors.fill: parent
                            path: cell.path
                            playing: cell.path === root.previewPath && column.inside > 0.9
                                && root.visible && Wallpapers.shown
                        }
                    }

                    MultiEffect {
                        anchors.fill: parent
                        source: content
                        opacity: cell.excluded ? 0.7 : 1
                        maskEnabled: true
                        maskSource: hexMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: cell.chosen || cell.hovered || cell.focused ? Theme.primary : Theme.alpha(Theme.outline, 0.5)
                            strokeWidth: cell.chosen || cell.hovered || cell.focused ? Math.max(2, 5 * root.u) : 1
                            fillColor: "transparent"
                            startX: 0
                            startY: root.hexH / 2
                            PathLine { x: root.hexW / 4; y: 0 }
                            PathLine { x: root.hexW * 3 / 4; y: 0 }
                            PathLine { x: root.hexW; y: root.hexH / 2 }
                            PathLine { x: root.hexW * 3 / 4; y: root.hexH }
                            PathLine { x: root.hexW / 4; y: root.hexH }
                            PathLine { x: 0; y: root.hexH / 2 }
                        }
                    }

                    // Fondo apagado para la rotación
                    Text {
                        anchors.centerIn: parent
                        visible: cell.excluded
                        text: "\uf070"
                        font.family: Theme.font.icons
                        font.pixelSize: Math.round(46 * root.u)
                        color: Theme.surfaceText
                    }

                    VideoBadge {
                        path: cell.path
                        width: Math.round(30 * root.u)
                        x: root.hexW * 0.70 - width / 2
                        y: root.hexH * 0.86 - height / 2
                    }

                    // Corazón: vacío al pasar el ratón, lleno si es favorito
                    Rectangle {
                        visible: cell.favorite || cell.hovered || cell.focused
                        x: cell.heartX
                        y: cell.heartY
                        width: cell.heartSize
                        height: cell.heartSize
                        radius: width / 2
                        color: Theme.alpha(Theme.surfaceContainer, 0.82)

                        Text {
                            anchors.centerIn: parent
                            text: cell.favorite ? "\uf004" : "\uf08a"
                            font.family: Theme.font.icons
                            font.pixelSize: Math.round(26 * root.u)
                            color: cell.favorite ? Theme.primary : Theme.surfaceText
                        }
                    }

                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        // Solo responde dentro del hexágono, no en las esquinas
                        containmentMask: QtObject {
                            function contains(point: point): bool {
                                const dx = Math.abs(point.x - root.hexW / 2);
                                const dy = Math.abs(point.y - root.hexH / 2);
                                return dy <= root.hexH / 2 && dx <= root.hexW / 2 - dy * (root.hexW / 4) / (root.hexH / 2);
                            }
                        }
                        enabled: column.inside > 0.9
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) Wallpapers.toggleExcluded(cell.path);
                            else if (mouse.x >= cell.heartX && mouse.x <= cell.heartX + cell.heartSize
                                     && mouse.y >= cell.heartY && mouse.y <= cell.heartY + cell.heartSize)
                                Wallpapers.toggleFavorite(cell.path);
                            else Wallpapers.apply(cell.path);
                        }
                    }
                }
            }
        }
    }
    }
    }
}
