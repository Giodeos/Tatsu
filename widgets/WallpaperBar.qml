pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import QtQuick.Shapes
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Barra del selector de fondos (minimalista)
//  Solo iconos, segmentos inclinados. Al pasar el ratón sale
//  una etiqueta. Parte 1: carpetas, actualizar, azar, cantidad.
// ============================================================

Item {
    id: root

    property real u: 1
    property bool menuOpen: false
    property int focusIndex: -1         // botón con foco de teclado (-1 = ninguno)
    property int menuCursor: 0
    readonly property int stripBase: 9      // 4 de tipo + 5 botones, luego las franjas
    readonly property int searchIndex: root.stripBase + Wallpapers.families.length
    readonly property int buttons: root.searchIndex + 5   // buscar, recientes, favoritos, ajustes, diseño
    property bool searchOpen: false

    signal releaseFocus()

    onMenuOpenChanged: {
        if (root.menuOpen) {
            root.menuCursor = 0;
            if (root.searchOpen) root.closeSearch();
        }
    }

    function openSearch() {
        root.menuOpen = false;
        searchInput.text = Wallpapers.searchText;
        root.searchOpen = true;
        searchInput.forceActiveFocus();
    }

    function closeSearch() {
        Wallpapers.searchText = searchInput.text;
        root.searchOpen = false;
        root.releaseFocus();
    }

    function moveFocus(delta) {
        root.focusIndex = Math.max(0, Math.min(root.buttons - 1, root.focusIndex + delta));
    }

    // Enter sobre el botón con foco (o sobre la carpeta del menú)
    function activate() {
        if (root.menuOpen) {
            const item = Wallpapers.folders[root.menuCursor];
            if (item) Wallpapers.toggleFolder(item.path);
            return;
        }
        const f = root.focusIndex;
        if (f === 0) Wallpapers.setType("all");
        else if (f === 1) Wallpapers.setType("pic");
        else if (f === 2) Wallpapers.setType("vid");
        else if (f === 3) Wallpapers.setType("we");
        else if (f === 4) root.menuOpen = true;
        else if (f === 5) Wallpapers.addFolder();
        else if (f === 6) Wallpapers.refresh();
        else if (f === 7) Wallpapers.toggleShuffle();
        else if (f === 8) Wallpapers.toggleRotation();
        else if (f >= root.stripBase && f < root.searchIndex) Wallpapers.toggleColor(Wallpapers.families[f - root.stripBase].id);
        else if (f === root.searchIndex) root.openSearch();
        else if (f === root.searchIndex + 1) Wallpapers.toggleRecent();
        else if (f === root.searchIndex + 2) Wallpapers.toggleFavoriteOnly();
        else if (f === root.searchIndex + 3) root.openSettings();
        else if (f === root.searchIndex + 4) Wallpapers.nextDesign();
    }

    function openSettings() {
        Wallpapers.close();
        // Con Waywallen instalado, el engranaje lo abre; si no, los Ajustes de Tatsu
        Quickshell.execDetached(["sh", "-c",
            "if command -v waywallen >/dev/null; then setsid -f waywallen >/dev/null 2>&1; "
            + "else qs -p \"$1\" ipc call settings toggle; fi", "sh", Quickshell.shellDir]);
    }

    function menuMove(delta) {
        root.menuCursor = Math.max(0, Math.min(Wallpapers.folders.length - 1, root.menuCursor + delta));
    }

    function menuRemove() {
        const item = Wallpapers.folders[root.menuCursor];
        if (!item) return;
        Wallpapers.removeFolder(item.path);
        root.menuCursor = Math.max(0, Math.min(root.menuCursor, Wallpapers.folders.length - 2));
    }

    readonly property real h: Math.round(38 * root.u)

    width: extras.x + extras.width
    height: root.h

    // Segmento inclinado (botón o dato)
    component Segment: Item {
        id: seg

        property real u: 1
        property string icon: ""
        property string label: ""     // texto fijo dentro del segmento
        property string tip: ""       // etiqueta al pasar el ratón
        property bool active: false
        property bool clickable: true
        property bool focused: false
        property real progress: -1    // mecha: 1 → 0 (-1 = sin mecha)
        property bool dimmed: false   // apagado (aún sin función)
        readonly property real slant: Math.round(11 * seg.u)
        readonly property bool hot: area.containsMouse && seg.clickable

        signal clicked()
        signal rightClicked()
        signal wheeled(real delta)

        width: content.width + 2 * seg.slant + Math.round(10 * seg.u)
        height: Math.round(38 * seg.u)
        opacity: seg.dimmed ? 0.38 : 1

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeColor: seg.active || seg.hot || seg.focused ? Theme.primary : Theme.alpha(Theme.outline, 0.4)
                strokeWidth: seg.focused ? 3 : 1
                fillColor: seg.active ? Theme.primary
                    : Theme.alpha(seg.hot || seg.focused ? Theme.surfaceContainerHighest : Theme.surfaceContainer, 0.88)
                startX: seg.slant
                startY: 0
                PathLine { x: seg.width; y: 0 }
                PathLine { x: seg.width - seg.slant; y: seg.height }
                PathLine { x: 0; y: seg.height }
                PathLine { x: seg.slant; y: 0 }
            }
        }

        Row {
            id: content
            anchors.centerIn: parent
            spacing: Math.round(7 * seg.u)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: seg.icon !== ""
                text: seg.icon
                font.family: Theme.font.icons
                font.pixelSize: Math.round(18 * seg.u)
                color: seg.active ? Theme.primaryText : Theme.primary
            }

            RyuText {
                anchors.verticalCenter: parent.verticalCenter
                visible: seg.label !== ""
                text: seg.label
                size: Math.round(14 * seg.u)
                weight: Theme.font.medium
                color: seg.active ? Theme.primaryText : Theme.surfaceText
            }
        }

        // Etiqueta flotante
        Rectangle {
            visible: (seg.hot || seg.focused) && seg.tip !== "" && !root.menuOpen
            z: 20
            anchors.horizontalCenter: parent.horizontalCenter
            y: seg.height + Math.round(6 * seg.u)
            width: tipText.width + Math.round(16 * seg.u)
            height: tipText.height + Math.round(8 * seg.u)
            radius: Theme.radius.sm
            color: Theme.alpha(Theme.surfaceContainerHighest, 0.96)
            border.width: 1
            border.color: Theme.alpha(Theme.outline, 0.4)

            RyuText {
                id: tipText
                anchors.centerIn: parent
                text: seg.tip
                size: Math.round(13 * seg.u)
                color: Theme.surfaceText
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            enabled: seg.clickable
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) seg.rightClicked();
                else seg.clicked();
            }
            onWheel: wheel => seg.wheeled(wheel.angleDelta.y)
        }

        // Mecha con llama: se va consumiendo hasta el próximo cambio
        Item {
            visible: seg.progress >= 0
            z: 5
            x: seg.slant
            y: -Math.round(10 * seg.u)
            width: seg.width - 2 * seg.slant
            height: Math.round(4 * seg.u)

            Rectangle {
                width: parent.width
                height: Math.max(1, Math.round(2 * seg.u))
                anchors.verticalCenter: parent.verticalCenter
                radius: height / 2
                color: Theme.alpha(Theme.outline, 0.35)
            }

            Rectangle {
                width: parent.width * Math.max(0, seg.progress)
                height: Math.max(2, Math.round(3 * seg.u))
                anchors.verticalCenter: parent.verticalCenter
                radius: height / 2
                color: Theme.primary
            }

            Text {
                x: parent.width * Math.max(0, seg.progress) - width / 2
                anchors.verticalCenter: parent.verticalCenter
                text: "\uf06d"
                font.family: Theme.font.icons
                font.pixelSize: Math.round(13 * seg.u)
                color: Theme.tertiary
            }
        }
    }

    Row {
        id: row
        spacing: Math.round(3 * root.u) - Math.round(11 * root.u)

        Segment {
            u: root.u
            label: "ALL"
            tip: "Todo"
            focused: root.focusIndex === 0
            active: Wallpapers.typeFilter === "all"
            onClicked: Wallpapers.setType("all")
        }

        Segment {
            u: root.u
            label: "PIC"
            tip: "Imágenes"
            focused: root.focusIndex === 1
            active: Wallpapers.typeFilter === "pic"
            onClicked: Wallpapers.setType("pic")
        }

        Segment {
            u: root.u
            label: "VID"
            tip: "Videos"
            focused: root.focusIndex === 2
            active: Wallpapers.typeFilter === "vid"
            onClicked: Wallpapers.setType("vid")
        }

        Segment {
            u: root.u
            label: "WE"
            tip: "Wallpaper Engine"
            focused: root.focusIndex === 3
            active: Wallpapers.typeFilter === "we"
            onClicked: Wallpapers.setType("we")
        }

        Segment {
            id: folderButton
            u: root.u
            icon: ""
            label: Wallpapers.activeFolders.length > 1 ? String(Wallpapers.activeFolders.length) : ""
            tip: "Carpetas"
            focused: root.focusIndex === 4
            active: root.menuOpen
            onClicked: root.menuOpen = !root.menuOpen
        }

        Segment {
            u: root.u
            icon: ""
            tip: "Agregar carpeta"
            focused: root.focusIndex === 5
            onClicked: {
                root.menuOpen = false;
                Wallpapers.addFolder();
            }
        }

        Segment {
            u: root.u
            icon: ""
            tip: "Actualizar"
            focused: root.focusIndex === 6
            onClicked: {
                root.menuOpen = false;
                Wallpapers.refresh();
            }
        }

        Segment {
            u: root.u
            icon: ""
            tip: Wallpapers.shuffle ? "Al azar: activado" : "Al azar: desactivado"
            focused: root.focusIndex === 7
            active: Wallpapers.shuffle
            onClicked: {
                root.menuOpen = false;
                Wallpapers.toggleShuffle();
            }
        }

        Segment {
            u: root.u
            icon: "\uf017"
            label: Wallpapers.rotating ? Wallpapers.intervalLabel : ""
            tip: Wallpapers.rotating
                ? "Rotación cada " + Wallpapers.intervalLabel + " · rueda o +/- cambian el tiempo"
                : "Rotación: apagada · clic para encender"
            focused: root.focusIndex === 8
            z: 3
            active: Wallpapers.rotating
            progress: Wallpapers.rotating ? Wallpapers.burn : -1
            onClicked: {
                root.menuOpen = false;
                Wallpapers.toggleRotation();
            }
            onWheeled: delta => Wallpapers.changeInterval(delta)
        }
    }

    // Cinta de franjas de color: un clic filtra, otro clic quita el filtro
    Row {
        id: strips
        x: row.width - Math.round(8 * root.u)
        spacing: Math.round(3 * root.u) - Math.round(11 * root.u)

        Repeater {
            model: Wallpapers.families

            ColorStrip {
                required property var modelData
                required property int index
                u: root.u
                swatch: modelData.color
                label: modelData.name
                count: Wallpapers.familyCounts[modelData.id] || 0
                picked: Wallpapers.colorFilter === modelData.id
                dimmed: Wallpapers.colorFilter !== "" && Wallpapers.colorFilter !== modelData.id
                focused: root.focusIndex === root.stripBase + index
                onClicked: {
                    root.menuOpen = false;
                    Wallpapers.toggleColor(modelData.id);
                }
            }
        }
    }

    // Buscar y Recientes, después de las franjas de color
    Row {
        id: extras
        x: strips.x + strips.width - Math.round(8 * root.u)
        spacing: Math.round(3 * root.u) - Math.round(11 * root.u)

        Segment {
            id: searchButton
            u: root.u
            icon: "\uf002"
            tip: Wallpapers.searchText !== "" ? "Búsqueda: " + Wallpapers.searchText : "Buscar por nombre"
            focused: root.focusIndex === root.searchIndex
            active: root.searchOpen || Wallpapers.searchText !== ""
            onClicked: root.searchOpen ? root.closeSearch() : root.openSearch()
        }

        Segment {
            u: root.u
            icon: "\uf0e2"
            tip: Wallpapers.recentOnly ? "Recientes: viendo solo los últimos"
                : Wallpapers.recents.length === 0 ? "Recientes: aún no hay" : "Recientes"
            focused: root.focusIndex === root.searchIndex + 1
            active: Wallpapers.recentOnly
            onClicked: {
                root.menuOpen = false;
                Wallpapers.toggleRecent();
            }
        }

        Segment {
            u: root.u
            icon: Wallpapers.favoriteOnly ? "\uf004" : "\uf08a"
            tip: Wallpapers.favoriteOnly ? "Favoritos: viendo solo los favoritos"
                : Wallpapers.favorites.length === 0 ? "Favoritos: aún no hay" : "Favoritos"
            focused: root.focusIndex === root.searchIndex + 2
            active: Wallpapers.favoriteOnly
            onClicked: {
                root.menuOpen = false;
                Wallpapers.toggleFavoriteOnly();
            }
        }

        Segment {
            u: root.u
            icon: "\uf013"
            tip: "Ajustes"
            focused: root.focusIndex === root.searchIndex + 3
            onClicked: root.openSettings()
        }

        Segment {
            u: root.u
            icon: "\uf009"
            tip: "Cambiar diseño: " + Wallpapers.designName
            focused: root.focusIndex === root.searchIndex + 4
            onClicked: {
                root.menuOpen = false;
                Wallpapers.nextDesign();
            }
        }

        Segment {
            u: root.u
            label: Wallpapers.loading ? "…" : String(Wallpapers.images.length)
            clickable: false
        }
    }

    // Campo de búsqueda: el filtro se aplica mientras se escribe
    Rectangle {
        id: searchBox

        x: extras.x + searchButton.x
        y: root.h + Math.round(8 * root.u)
        width: Math.round(360 * root.u)
        height: Math.round(40 * root.u)
        visible: root.searchOpen
        z: 5
        radius: Theme.radius.lg
        color: Theme.alpha(Theme.surfaceContainer, 0.96)
        border.width: 1
        border.color: Theme.alpha(Theme.primary, 0.7)

        RyuText {
            visible: searchInput.text === ""
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(14 * root.u)
            text: "Buscar por nombre…"
            size: Math.round(15 * root.u)
            color: Theme.surfaceVariantText
        }

        TextInput {
            id: searchInput
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round(14 * root.u)
            width: parent.width - Math.round(28 * root.u)
            clip: true
            font.family: Theme.font.ui
            font.pixelSize: Math.round(15 * root.u)
            color: Theme.surfaceText
            selectionColor: Theme.primary
            selectedTextColor: Theme.primaryText

            onTextChanged: if (root.searchOpen) searchDelay.restart()

            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) {
                    searchInput.text = "";
                    root.closeSearch();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Down) {
                    root.closeSearch();
                    event.accepted = true;
                }
            }
        }
    }

    Timer {
        id: searchDelay
        interval: 250
        onTriggered: Wallpapers.searchText = searchInput.text
    }

    // Lista de carpetas: crece hasta 8 filas y luego usa scroll
    Rectangle {
        id: menu

        readonly property real rowH: Math.round(36 * root.u)
        readonly property real listH: Math.min(Wallpapers.folders.length, 8) * menu.rowH

        x: folderButton.x
        y: root.h + Math.round(8 * root.u)
        width: Math.round(480 * root.u)
        height: menu.listH + Math.round(52 * root.u)
        visible: root.menuOpen
        radius: Theme.radius.lg
        color: Theme.alpha(Theme.surfaceContainer, 0.96)
        border.width: 1
        border.color: Theme.alpha(Theme.primary, 0.7)

        // Absorbe los clics dentro del menú
        MouseArea {
            anchors.fill: parent
            onWheel: wheel => wheel.accepted = false
        }

        ListView {
            id: menuList
            x: Math.round(8 * root.u)
            y: Math.round(8 * root.u)
            width: parent.width - Math.round(16 * root.u)
            height: menu.listH
            clip: true
            model: Wallpapers.folders
            currentIndex: root.menuCursor
            boundsBehavior: Flickable.StopAtBounds

            onCurrentIndexChanged: menuList.positionViewAtIndex(menuList.currentIndex, ListView.Contain)

            delegate: Rectangle {
                id: entry

                required property var modelData
                required property int index
                readonly property bool on: Wallpapers.activeFolders.indexOf(entry.modelData.path) >= 0

                width: menuList.width
                height: menu.rowH
                radius: Theme.radius.sm
                color: entry.index === root.menuCursor ? Theme.alpha(Theme.primary, 0.22)
                    : entryArea.containsMouse ? Theme.alpha(Theme.surfaceContainerHighest, 0.7) : "transparent"

                Text {
                    id: check
                    x: Math.round(12 * root.u)
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.on ? "\uf046" : "\uf096"
                    font.family: Theme.font.icons
                    font.pixelSize: Math.round(18 * root.u)
                    color: entry.on ? Theme.primary : Theme.surfaceVariantText
                }

                RyuText {
                    anchors.left: check.right
                    anchors.leftMargin: Math.round(12 * root.u)
                    anchors.right: count.left
                    anchors.rightMargin: Math.round(12 * root.u)
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    text: entry.modelData.name
                    size: Math.round(16 * root.u)
                    color: Theme.surfaceText
                }

                RyuText {
                    id: count
                    anchors.right: parent.right
                    anchors.rightMargin: Math.round(14 * root.u)
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.count
                    size: Math.round(14 * root.u)
                    color: Theme.surfaceVariantText
                }

                MouseArea {
                    id: entryArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onEntered: root.menuCursor = entry.index
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) Wallpapers.removeFolder(entry.modelData.path);
                        else Wallpapers.toggleFolder(entry.modelData.path);
                    }
                }
            }
        }

        RyuText {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Math.round(16 * root.u)
            anchors.rightMargin: Math.round(16 * root.u)
            anchors.bottomMargin: Math.round(12 * root.u)
            elide: Text.ElideRight
            text: Wallpapers.sources.length === 0
                ? "Sin carpetas. Usa + para agregar una."
                : "Enter: marcar · Supr o clic derecho: quitar · Esc: volver"
            size: Math.round(13 * root.u)
            color: Theme.surfaceVariantText
        }
    }
}
