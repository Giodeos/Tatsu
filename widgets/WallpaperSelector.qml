pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Selector de fondos (pantalla completa)
//  Flota sobre el fondo, sin recuadro. Se queda abierto al
//  elegir; se cierra con Esc o clic en zona libre.
// ============================================================

PanelWindow {
    id: root

    screen: Quickshell.screens.find(s => s.name === Wallpapers.screenName) ?? Quickshell.screens[0]

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: Wallpapers.shown || stage.opacity > 0

    // "dock": KWin lo trata como panel y no cancela "mostrar escritorio"
    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Wallpapers.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property real u: Math.min(root.width / 2560, root.height / 1440)

    // Diseño en uso
    readonly property var view: root.viewFor(Wallpapers.design)

    function viewFor(id) {
        return id === "gallery" ? gallery : id === "slices" ? slices : id === "film" ? film : hive;
    }

    Connections {
        target: Wallpapers
        function onDesignChanged() {
            const next = root.viewFor(Wallpapers.design);
            [hive, gallery, slices, film].filter(v => v !== next).forEach(v => {
                v.cursorVisible = false;
                v.leave();
            });
            if (Wallpapers.shown) next.enter();
        }
        function onShownChanged() {
            if (Wallpapers.shown) {
                root.view.enter();
                keys.forceActiveFocus();
            } else {
                bar.menuOpen = false;
                bar.searchOpen = false;
                bar.focusIndex = -1;
                root.view.cursorVisible = false;
                root.view.leave();
            }
        }
        // Al cambiar de carpeta o actualizar, la colmena vuelve a brotar
        function onPickerOpenChanged() {
            if (!Wallpapers.pickerOpen && Wallpapers.shown)
                keys.forceActiveFocus();
        }
        function onImagesChanged() {
            if (Wallpapers.shown && Wallpapers.images.length > 0)
                root.view.enter();
        }
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            const inBar = bar.focusIndex >= 0;
            const key = event.key;
            if (key === Qt.Key_Escape) {
                if (bar.menuOpen) bar.menuOpen = false;
                else if (inBar) bar.focusIndex = -1;
                else Wallpapers.close();
            } else if (key === Qt.Key_Up) {
                if (bar.menuOpen) bar.menuMove(-1);
                else if (!inBar) {
                    root.view.cursorVisible = true;
                    if (!root.view.moveRow(-1)) bar.focusIndex = 0;
                }
            } else if (key === Qt.Key_Down) {
                if (bar.menuOpen) bar.menuMove(1);
                else if (inBar) {
                    bar.focusIndex = -1;
                    root.view.cursorVisible = true;
                } else {
                    root.view.cursorVisible = true;
                    root.view.moveRow(1);
                }
            } else if (key === Qt.Key_Left || key === Qt.Key_Right) {
                const dir = key === Qt.Key_Right ? 1 : -1;
                if (bar.menuOpen) {
                    if (dir < 0) bar.menuOpen = false;
                } else if (inBar) bar.moveFocus(dir);
                else {
                    root.view.cursorVisible = true;
                    root.view.scrollBy(dir * root.view.step);
                }
            } else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) {
                if (inBar) bar.activate();
                else root.view.activate();
            } else if (key === Qt.Key_Plus || key === Qt.Key_Equal) {
                Wallpapers.changeInterval(1);
            } else if (key === Qt.Key_Minus) {
                Wallpapers.changeInterval(-1);
            } else if (key === Qt.Key_F) {
                if (!inBar && !bar.menuOpen) root.view.toggleFavorite();
            } else if (key === Qt.Key_X) {
                if (!inBar && !bar.menuOpen) root.view.toggleExcluded();
            } else if (key === Qt.Key_Delete || key === Qt.Key_Backspace) {
                if (bar.menuOpen) bar.menuRemove();
                else if (!inBar) root.view.toggleExcluded();
            }
            event.accepted = true;
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: {
            if (bar.searchOpen) bar.closeSearch();
            else if (bar.menuOpen) bar.menuOpen = false;
            else Wallpapers.close();
        }
        onWheel: wheel => {
            const delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x;
            root.view.scrollBy(-delta / 120 * root.view.step);
        }
    }

    Item {
        id: stage
        anchors.fill: parent
        opacity: Wallpapers.shown ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.InCubic } }

        // Punto casi invisible en movimiento: obliga a redibujar la ventana para
        // que la vista previa de los videos avance (en la Cinta ya lo hacen las
        // perforaciones)
        Rectangle {
            width: 1
            height: 1
            color: Theme.primary
            opacity: 0.01

            NumberAnimation on x {
                from: 0
                to: 1
                duration: 1000
                loops: Animation.Infinite
                running: Wallpapers.shown && Wallpapers.typeFilter !== "pic"
            }
        }

        WallpaperHive {
            id: hive
            visible: Wallpapers.design === "hive"
            u: root.u * 0.92
            width: parent.width
            anchors.centerIn: parent
            anchors.verticalCenterOffset: Math.round(16 * root.u)
        }

        WallpaperGallery {
            id: gallery
            visible: Wallpapers.design === "gallery"
            u: root.u
            anchors.fill: parent
            anchors.topMargin: Math.round(32 * root.u)
        }

        WallpaperSlices {
            id: slices
            visible: Wallpapers.design === "slices"
            u: root.u
            anchors.fill: parent
            anchors.topMargin: Math.round(32 * root.u)
        }

        WallpaperFilm {
            id: film
            visible: Wallpapers.design === "film"
            u: root.u
            anchors.fill: parent
            anchors.topMargin: Math.round(32 * root.u)
        }

        WallpaperBar {
            id: bar
            u: root.u
            z: 10
            anchors.horizontalCenter: parent.horizontalCenter
            // Debajo de la barra de Tatsu, sin montarse
            onReleaseFocus: keys.forceActiveFocus()
            // En Emaki baja hasta quedar justo encima de la cinta
            y: Wallpapers.design === "film"
                ? film.y + film.stripTop - height - Math.round(40 * root.u)
                : Theme.barPosition === "top" ? Theme.size.barHeight + Theme.size.barGap + Theme.size.frame + 26 : 30

            Behavior on y { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
        }

        FolderPicker {
            anchors.fill: parent
            z: 30
            u: root.u
            open: Wallpapers.pickerOpen
            onPicked: path => Wallpapers.addSource(path)
            onClosed: Wallpapers.closePicker()
        }

        RyuText {
            anchors.centerIn: parent
            visible: Wallpapers.images.length === 0
            text: Wallpapers.loading ? "Leyendo fondos…"
                : Wallpapers.sources.length === 0 && Wallpapers.typeFilter !== "we" ? "Aún no hay carpetas.\nUsa el botón + para agregar una."
                : Wallpapers.recentOnly && Wallpapers.recents.length === 0 ? "Aún no hay fondos recientes."
                : Wallpapers.favoriteOnly && Wallpapers.favorites.length === 0 ? "Aún no hay favoritos.\nUsa el corazón o la tecla F."
                : Wallpapers.searchText.trim() !== "" ? "Ningún fondo con ese nombre."
                : Wallpapers.colorFilter !== "" ? (Wallpapers.coloring ? "Analizando colores…" : "Ningún fondo de ese color.")
                : Wallpapers.typeFilter === "we" ? "Steam todavía no tiene fondos de Wallpaper Engine.\nInstálalo en Steam y suscríbete a fondos: aparecerán aquí solos."
                : Wallpapers.typeFilter === "vid" ? "No hay videos en las carpetas marcadas."
                : Wallpapers.typeFilter === "pic" ? "No hay imágenes en las carpetas marcadas."
                : "No hay fondos en las carpetas marcadas."
            horizontalAlignment: Text.AlignHCenter
            size: Theme.font.lg
            color: Theme.clockText
        }
    }
}
