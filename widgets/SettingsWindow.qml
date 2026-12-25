import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Panel de ajustes (4.20)
//  No tapa la barra: los cambios se ven en vivo en ella.
//  Se cierra con Esc, con la ✕ o con clic afuera.
//
//  Teclado (aprobado 2026-12-12; todo se decide en Keys.onPressed de "keys"):
//    Tab / Shift+Tab   recorren los controles en orden, con vuelta al final:
//                      · afuera de la sección: menú lateral → pie (Ayuda, …)
//                      · dentro de la sección: menú lateral → opciones → pie
//    Enter / ▶         en el menú lateral: entran a la sección (si no tiene controles, nada)
//    Retroceso         vuelve al menú lateral (también Shift+Tab desde la primera opción)
//    ▲ ▼               anterior / siguiente control (nunca cambian de menú)
//    ◀ ▶               control vecino de la misma fila (botones del pie); los controles
//                      con valor (opciones, deslizadores, listas) usan ◀ ▶ por su cuenta
//    Enter / Espacio   pulsar
//    Esc               cierra lista, aviso o panel (con el aviso si hay cambios);
//                      dentro de un campo de texto, vuelve al menú lateral
//  En el menú lateral: ▲ ▼ cambian de sección al instante.
//
//  "Dentro de la sección" = el foco está en un control del contenido; "afuera" = el
//  foco está en el menú lateral. El foco en el pie no cambia nada.
//  Un control entra en la lista si tiene kbNav: true (y está visible y habilitado).
//  Los controles nuevos solo necesitan eso para entrar al recorrido.
//
//  Márgenes: "edge" es la distancia de la ✕ al borde de arriba y al borde derecho.
//  El título «Ajustes Ryu» y el menú lateral usan esa misma distancia arriba y a la
//  izquierda; todo lo demás (línea divisoria, contenido, pie) se calcula desde el
//  menú lateral y se acomoda solo. La A del título queda alineada con la A de
//  «Apariencia» (mismo margen interno que el texto de las entradas).
//
//  Contenido: su borde superior queda a la altura del borde superior de la primera
//  sección del menú lateral. view.pad es el margen interno que evita que se corte
//  el anillo de foco del primer control (la zona de contenido recorta lo que sobresale).
//
//  Aviso y Ayuda: al abrirse, el foco pasa a un punto invisible (no queda ningún
//  anillo atrás); solo se mueve la marca de la ventana (◀ ▶ o Tab para elegir,
//  Enter para confirmar). Al cerrarse, el foco vuelve al control anterior.
//  Aviso «Hay cambios sin aplicar»: empieza en Aplicar; Descartar y Aplicar no
//  cierran el panel. Ayuda: empieza en Entendido.
//
//  Enlaces: se abren con "gio open" (navegador predeterminado del usuario).
//  "xdg-open" no sirve aquí: en KDE decide por su cuenta y abría Chromium.
//
//  Mientras hay un módulo de KDE abierto desde el panel, el panel
//  baja de capa (queda detrás como marco) y suelta el teclado.
//  La ventana de KDE tapa la ✕: primero se cierra KDE y luego Ryu.
//
//  Sección Tiempo (4.20g): reloj (borrador + Aplicar), dirección iCal de Google
//  Calendar (se guarda al instante con su botón; vive fuera de settings.json) y
//  ciudad del clima (se busca con Enter y se aplica con Aplicar). A la derecha,
//  bajo las cajas del reloj, una caja del mismo estilo muestra el clima de la
//  ciudad elegida sin tocar el clima real. Los textos de las vistas previas llevan
//  una sangría (previewIndent) para arrancar alineados con el interior de su caja.
// ============================================================

PanelWindow {
    id: root

    screen: Quickshell.screens.find(s => s.name === SettingsPanel.screenName) ?? Quickshell.screens[0]
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: SettingsPanel.shown
    // Si KWin cierra la ventana por fuera (Super+Q), se sincroniza el estado
    onVisibleChanged: {
        if (!visible && SettingsPanel.shown) SettingsPanel.close();
    }
    WlrLayershell.namespace: "ryu-settings"
    WlrLayershell.layer: root.kdeOpen ? WlrLayer.Bottom : WlrLayer.Top
    WlrLayershell.keyboardFocus: SettingsPanel.shown && !root.kdeOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Desenfoque del fondo detrás del panel (ajuste Desenfoque)
    BackgroundEffect.blurRegion: SettingsPanel.shown && Theme.blurStrength > 0 ? panelRegion : null
    Region {
        id: panelRegion
        x: panel.x
        y: panel.y
        width: panel.width
        height: panel.height
        radius: panel.radius
    }

    readonly property var sections: [
        { id: "appearance", label: "Apariencia" },
        { id: "bar", label: "Ryubar" },
        { id: "fonts", label: "Textos" },
        { id: "clock", label: "Tiempo" },
        { id: "desktop", label: "Escritorio" },
        { id: "dock", label: "Tana Dock" },
        { id: "windows", label: "Ventanas y avisos" },
        { id: "toggles", label: "Interruptores" },
        { id: "gaming", label: "Modo Gaming" },
        { id: "kde", label: "Preferencias KDE" }
    ]
    readonly property string section: SettingsPanel.section
    function iconOf(id) {
        var alias = { fonts: "texts", clock: "time" };
        for (var i = 0; i < Wheel.sections.length; i++) {
            var sec = Wheel.sections[i];
            if (sec.id === id || sec.id === alias[id]) return sec.icon;
        }
        return 0xF0493;
    }

    readonly property string repo: "https://github.com/Giodeos/Tatsu"

    // ---------- Teclado ----------
    // true cuando el foco está (o estuvo por última vez) en un control del contenido;
    // false cuando está en el menú lateral. Decide si Tab recorre las opciones.
    property bool inSection: false
    // Botón marcado en el aviso: 0 = Cancelar, 1 = Descartar, 2 = Aplicar
    property int askIndex: 2
    // Botón marcado en la Ayuda: 0 = Reportar o comentar, 1 = Entendido
    property int helpIndex: 1
    // Control que tenía el foco antes de abrir el aviso o la Ayuda
    property Item returnFocus: null
    readonly property bool dialogOpen: SettingsPanel.asking || SettingsPanel.helping

    // Acción de un botón del aviso (con teclado o con mouse). Ninguna cierra el panel.
    function askAction(index) {
        if (index === 0) SettingsPanel.asking = false;
        else if (index === 1) { SettingsPanel.discard(); SettingsPanel.asking = false; }
        else if (SettingsPanel.apply()) SettingsPanel.asking = false;
    }

    // Enter: ejecuta el botón marcado del aviso o de la Ayuda
    function confirmKey() {
        if (SettingsPanel.asking) {
            root.askAction(root.askIndex);
        } else if (SettingsPanel.helping) {
            if (root.helpIndex === 0) root.openLink(root.repo + "/issues/new");
            else SettingsPanel.helping = false;
        }
    }

    // El foco pasa a un punto invisible al abrir el aviso o la Ayuda
    // y vuelve al control anterior al cerrarlos.
    function dialogFocus(opened) {
        if (opened) {
            root.returnFocus = keys.Window.activeFocusItem;
            trap.forceActiveFocus();
        } else if (!root.dialogOpen) {
            const it = root.returnFocus;
            root.returnFocus = null;
            if (it && it !== trap && it !== keys) it.forceActiveFocus();
            else trap.forceActiveFocus();
        }
    }

    // ¿"item" está dentro de "container" (o es él mismo)?
    function isInside(item, container) {
        let p = item;
        while (p) {
            if (p === container) return true;
            p = p.parent;
        }
        return false;
    }

    // Todos los controles del teclado, en orden de pantalla
    // (menú lateral, contenido, pie). Solo visibles y habilitados.
    function collect() {
        const out = [];
        const walk = it => {
            if (!it || !it.visible) return;
            if (it.kbNav === true && it.enabled) out.push(it);
            const ch = it.children;
            for (let i = 0; i < ch.length; ++i) walk(ch[i]);
        };
            walk(panel);
            return out;
    }

    // Lista que recorre Tab: afuera de la sección se saltan las opciones
    function navList() {
        return root.collect().filter(it => root.inSection || !root.isInside(it, content));
    }

    // Posición en la lista del control que tiene el foco (o de su control padre); -1 si ninguno
    function navIndex(list) {
        let cur = keys.Window.activeFocusItem;
        let i = -1;
        while (cur && i < 0) {
            i = list.indexOf(cur);
            cur = cur.parent;
        }
        return i;
    }

    // Tab (step = 1) y Shift+Tab (step = -1): con vuelta al final
    function navMove(step) {
        const list = root.navList();
        if (list.length === 0) return;
        const i = root.navIndex(list);
        const n = i < 0 ? (step > 0 ? 0 : list.length - 1)
        : (i + step + list.length) % list.length;
        list[n].forceActiveFocus();
    }

    // ▲ (dir = -1) y ▼ (dir = 1): control anterior / siguiente, sin vuelta
    // y sin entrar ni salir del menú lateral (para eso: Tab, Enter, Retroceso).
    function navVert(dir) {
        const list = root.navList().filter(it => !root.isInside(it, side));
        if (list.length === 0) return;
        const i = root.navIndex(list);
        if (i < 0) {
            root.navMove(dir);
            return;
        }
        list[Math.max(0, Math.min(list.length - 1, i + dir))].forceActiveFocus();
    }

    // ¿Están los dos controles en la misma fila de la pantalla?
    function sameRow(a, b) {
        const pa = a.mapToItem(null, 0, 0);
        const pb = b.mapToItem(null, 0, 0);
        return Math.abs(pa.y - pb.y) < Math.max(a.height, b.height) / 2;
    }

    // ◀ (dir = -1) y ▶ (dir = 1): vecino de la misma fila; sin vecino no hace nada
    function navHoriz(dir) {
        const list = root.navList();
        const i = root.navIndex(list);
        if (i < 0) {
            root.navMove(dir);
            return;
        }
        const n = i + dir;
        if (n >= 0 && n < list.length && !root.isInside(list[n], side) && root.sameRow(list[i], list[n]))
            list[n].forceActiveFocus();
    }

    // Foco a la sección activa del menú lateral
    function toSidebar() {
        const i = root.sections.findIndex(s => s.id === root.section);
        const it = sideRep.itemAt(i);
        if (it) it.forceActiveFocus();
    }

    // Enter o ▶ en el menú lateral: entra al primer control de la sección.
    // Si la sección todavía no tiene controles, no hace nada.
    function enterSection() {
        const first = root.collect().find(it => root.isInside(it, content));
        if (first) first.forceActiveFocus();
    }

    // Menú lateral: elige la sección i y le pasa el foco
    function goSection(i) {
        if (i < 0 || i >= root.sections.length) return;
        SettingsPanel.section = root.sections[i].id;
        const it = sideRep.itemAt(i);
        if (it) it.forceActiveFocus();
    }

    // Desplaza el contenido para que el control enfocado se vea
    function reveal(item) {
        if (!item || !root.isInside(item, content)) return;
        const y = item.mapToItem(view.contentItem, 0, 0).y;
        const maxY = Math.max(0, view.contentHeight - view.height);
        if (y < view.contentY) view.contentY = Math.max(0, y - Theme.spacing.lg);
        else if (y + item.height > view.contentY + view.height)
            view.contentY = Math.min(maxY, y + item.height - view.height + Theme.spacing.lg);
    }

    // Se cierra el panel para que no tape el navegador (el borrador se conserva).
    // "gio open" abre el enlace en el navegador predeterminado del usuario.
    function openLink(url) {
        SettingsPanel.close();
        Quickshell.execDetached(["gio", "open", url]);
    }

    // ---------- Módulos de KDE ----------
    // true mientras scripts/ryu-kde-open siga corriendo (ventana de KDE abierta)
    readonly property bool kdeOpen: kdeProc.running
    onKdeOpenChanged: SettingsPanel.kdeOpen = root.kdeOpen
    // Margen entre la ventana de KDE y el borde del panel (arriba, derecha y abajo)
    readonly property int kdeMargin: Theme.spacing.lg
    // Distancia de la ✕ al borde de arriba y al borde derecho del panel.
    // El título y el menú lateral usan la misma distancia arriba y a la izquierda.
    readonly property int edge: root.kdeMargin + Theme.spacing.sm

    Process { id: kdeProc }

    // Dónde empieza el panel dentro del monitor. El panel respeta las franjas
    // de reserva de la barra (Exclusion.qml). Los dos lados sin barra reservan
    // lo mismo (el marco de Ryūketsu, o 0 en los flotantes), así que:
    //   f = diferencia en el eje sin barra / 2
    //   lado de la barra = diferencia total en su eje - f
    function panelOrigin() {
        const dw = root.screen.width - root.width;
        const dh = root.screen.height - root.height;
        const pos = Theme.barPosition;
        if (pos === "left" || pos === "right") {
            const f = dh / 2;
            return { x: pos === "left" ? dw - f : f, y: f };
        }
        const f = dw / 2;
        return { x: f, y: pos === "top" ? dh - f : f };
    }

    // Abre un módulo de KDE empezando en la esquina de "item" (el espacio kdeSlot)
    // y ocupando hasta el borde derecho del panel y hasta encima de los botones,
    // con el mismo margen (kdeMargin) arriba, a la derecha y abajo.
    function openKde(module, item) {
        if (kdeProc.running) return;
        const m = root.kdeMargin;
        const s = item.mapToItem(null, 0, 0);
        const t = panel.mapToItem(null, 0, 0);
        const o = root.panelOrigin();
        const x0 = s.x;
        const y0 = t.y + m;
        const x1 = t.x + panel.width - m;
        const y1 = t.y + panel.height - footer.height - m;
        kdeProc.command = [
            Quickshell.shellDir + "/scripts/ryu-kde-open",
            String(Math.round(root.screen.x + o.x + x0)),
            String(Math.round(root.screen.y + o.y + y0)),
            String(Math.max(480, Math.round(x1 - x0))),
            String(Math.max(480, Math.round(y1 - y0))),
            module
        ];
        kdeProc.running = true;
    }

    readonly property var help: ({
        "appearance": "• Los cambios se ven en la vista previa y llegan a la barra con Aplicar.\n"
        + "• Los colores del esquema matugen solo se ven después de Aplicar.\n"
        + "• Si los colores no cambian, elige de nuevo el fondo (Super+Ctrl+W).\n\n",
                                 "bar": "• Elige un diseño y una posición; luego pulsa Aplicar.\n"
                                 + "• Para volver a Ryūketsu arriba: Predeterminados y Aplicar.\n\n",
                                 "clock": "• El reloj y la ciudad se aplican con Aplicar; la vista previa de la derecha muestra el reloj.\n"
                                 + "• Para cambiar la ciudad: escribe el nombre, pulsa Enter y elige un resultado; su clima aparece a la derecha antes de aplicar.\n"
                                 + "• La dirección iCal se guarda al instante con su botón Guardar.\n\n",
                                 "desktop": "• El diseño del lanzador y del selector de fondos se aplica con Aplicar; las fotos de la derecha muestran cómo se ve cada uno.\n• La escala de cada pantalla se cambia en KDE: el botón abre ese módulo.\n\n",
                                 "windows": "• Grosor del borde marca la ventana activa; se ve al pulsar Aplicar.\n• Los botones de animaciones abren el módulo de KDE que corresponde.\n• No molestar actúa al instante; las duraciones se aplican con Aplicar.\n• Con No molestar solo salen las urgentes; el resto queda en el historial de la campana.\n\n",
                                 "gaming": "• Aquí todo se guarda al instante.\n• Olvidar un control hace que se vuelva a preguntar al conectarlo.\n\n",
                                 "general": "Problemas comunes\n"
                                 + "• Vincular un control o audífonos por Bluetooth: pon el dispositivo en modo de emparejar, "
                                 + "señala el ícono de Bluetooth de la barra, pulsa Buscar y luego Emparejar.\n"
                                 + "• Sin sonido o salida equivocada: señala el ícono de volumen y elige la salida.\n"
                                 + "• Sin internet: señala el ícono de red y revisa el cable o el Wi-Fi."
    })

    Rectangle {
        anchors.fill: parent
        // Esquinas redondeadas como la esquina interior del marco, para que el velo no asome
        radius: Theme.radius.xl
        color: Theme.alpha(Theme.shadow, 0.35)

        MouseArea {
            anchors.fill: parent
            // Con una ventana de KDE abierta, el panel no se cierra
            onClicked: { if (!root.kdeOpen) SettingsPanel.requestClose(); }
        }
    }

    // FocusScope: si el control enfocado se deshabilita u oculta, el foco
    // vuelve aquí y el teclado (Escape incluido) sigue funcionando.
    FocusScope {
        id: keys
        anchors.fill: parent
        focus: true

        // Punto de foco invisible: no tiene anillo. Recibe el teclado mientras
        // hay un aviso o la Ayuda abiertos y al abrir el panel.
        Item { id: trap }

        Keys.onPressed: event => {
            const k = event.key;

            if (k === Qt.Key_Escape) {
                if (SettingsPanel.asking) SettingsPanel.asking = false;
                else if (SettingsPanel.helping) SettingsPanel.helping = false;
                else SettingsPanel.requestClose();
                event.accepted = true;
                return;
            }

            // Aviso o Ayuda abiertos: el teclado es solo de esa ventana
            if (root.dialogOpen) {
                if (SettingsPanel.asking) {
                    if (k === Qt.Key_Left) root.askIndex = Math.max(0, root.askIndex - 1);
                    else if (k === Qt.Key_Right) root.askIndex = Math.min(2, root.askIndex + 1);
                    else if (k === Qt.Key_Tab) root.askIndex = (root.askIndex + 1) % 3;
                    else if (k === Qt.Key_Backtab) root.askIndex = (root.askIndex + 2) % 3;
                } else {
                    if (k === Qt.Key_Left || k === Qt.Key_Up) root.helpIndex = 0;
                    else if (k === Qt.Key_Right || k === Qt.Key_Down) root.helpIndex = 1;
                    else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) root.helpIndex = 1 - root.helpIndex;
                }
                if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.confirmKey();
                event.accepted = true;
                return;
            }

            // Recorrido normal por los controles del panel
            if (k === Qt.Key_Tab) {
                root.navMove(1);
                event.accepted = true;
            } else if (k === Qt.Key_Backtab) {
                root.navMove(-1);
                event.accepted = true;
            } else if (k === Qt.Key_Down) {
                root.navVert(1);
                event.accepted = true;
            } else if (k === Qt.Key_Up) {
                root.navVert(-1);
                event.accepted = true;
            } else if (k === Qt.Key_Right) {
                root.navHoriz(1);
                event.accepted = true;
            } else if (k === Qt.Key_Left) {
                root.navHoriz(-1);
                event.accepted = true;
            } else if (k === Qt.Key_Backspace) {
                root.toSidebar();
                event.accepted = true;
            }
        }

        // El teclado solo llega si hay un punto con foco: se lo pedimos
        // al mostrar el panel (sin anillo) y al volver de la ventana de KDE.
        Connections {
            target: root
            function onVisibleChanged() {
                if (root.visible) {
                    root.inSection = false;
                    trap.forceActiveFocus();
                }
            }
            function onKdeOpenChanged() { if (!root.kdeOpen) keys.forceActiveFocus(); }
        }
        // Aviso y Ayuda: el foco pasa a la ventana abierta y vuelve al cerrarla
        Connections {
            target: SettingsPanel
            function onAskingChanged() {
                if (SettingsPanel.asking) root.askIndex = 2;
                root.dialogFocus(SettingsPanel.asking);
            }
            function onHelpingChanged() {
                if (SettingsPanel.helping) root.helpIndex = 1;
                root.dialogFocus(SettingsPanel.helping);
            }
        }
        // Dónde está el foco: menú lateral = afuera de la sección, contenido = dentro.
        // El control enfocado siempre queda a la vista.
        Connections {
            target: keys.Window
            function onActiveFocusItemChanged() {
                const it = keys.Window.activeFocusItem;
                if (root.isInside(it, side)) root.inSection = false;
                else if (root.isInside(it, content)) root.inSection = true;
                root.reveal(it);
            }
        }
        Component.onCompleted: trap.forceActiveFocus()

        Rectangle {
            id: panel
            anchors.fill: parent
            anchors.margins: Theme.spacing.sm
            // Concéntrica con la esquina interior del marco: radio del marco menos la separación
            radius: Math.max(0, Theme.radius.xl - Theme.spacing.sm)
            color: Theme.panelBackground
            border.width: Theme.borderWidth
            border.color: Theme.primary

            MouseArea { anchors.fill: parent }

            Column {
                id: side
                // Misma distancia al borde que la ✕ (arriba y derecha)
                x: root.edge
                y: root.edge
                width: 220
                spacing: Theme.spacing.xs

                RyuText {
                    // Misma sangría que el texto de las entradas: la A queda
                    // alineada con la A de «Apariencia»
                    x: Theme.spacing.md
                    height: 40
                    text: "Ajustes Tatsu"
                    color: Theme.surfaceText
                    size: Theme.font.lg
                    weight: Theme.font.bold
                }

                Repeater {
                    id: sideRep
                    model: root.sections

                    Rectangle {
                        id: entry
                        required property var modelData
                        required property int index
                        readonly property bool active: root.section === entry.modelData.id

                        // Solo la sección activa entra en la lista del teclado
                        property bool kbNav: entry.active

                        width: side.width
                        height: 38
                        radius: Theme.radius.md
                        color: Theme.alpha(Theme.primary, entry.active ? 0.22 : (hover.containsMouse ? 0.1 : 0))

                        // ▲ ▼ cambian de sección; Enter o ▶ entran a la sección
                        Keys.onUpPressed: root.goSection(entry.index - 1)
                        Keys.onDownPressed: root.goSection(entry.index + 1)
                        Keys.onLeftPressed: {}
                        Keys.onRightPressed: root.enterSection()
                        Keys.onReturnPressed: root.enterSection()
                        Keys.onEnterPressed: root.enterSection()
                        Keys.onSpacePressed: root.enterSection()

                        RyuText {
                            x: Theme.spacing.md + 32
                            anchors.verticalCenter: parent.verticalCenter
                            text: entry.modelData.label
                            color: entry.active ? Theme.primary : Theme.surfaceText
                            size: Theme.font.md
                        }

                        Text {
                            x: Theme.spacing.md
                            width: 24
                            horizontalAlignment: Text.AlignHCenter
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(root.iconOf(entry.modelData.id))
                            font.family: Theme.font.icons
                            font.pixelSize: 18
                            color: entry.active ? Theme.primary : Theme.surfaceText
                        }

                        // Anillo de foco (teclado)
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -2
                            radius: Theme.radius.md + 2
                            color: "transparent"
                            border.width: 2
                            border.color: Theme.surfaceText
                            visible: entry.activeFocus
                        }

                        MouseArea {
                            id: hover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsPanel.section = entry.modelData.id;
                                entry.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            Rectangle {
                x: side.x + side.width + Theme.spacing.lg
                width: 1
                height: parent.height
                color: Theme.alpha(Theme.primary, 0.35)
            }

            Item {
                id: kdeFull
                x: side.x + side.width + Theme.spacing.lg + 1 + root.kdeMargin
                y: 0
                width: 1
                height: 1
            }

            RyuText {
                visible: root.section === "kde"
                x: view.x + Theme.spacing.xl
                y: side.y
                height: 40
                text: "Preferencias del sistema"
                color: Theme.surfaceText
                size: Theme.font.lg
                weight: Theme.font.bold
            }

            Flickable {
                id: view
                // Margen interno: la zona de contenido recorta lo que sobresale, y sin
                // él se corta el anillo de foco del primer control.
                readonly property int pad: 8

                x: side.x + side.width + Theme.spacing.lg + 1
                // El contenido (content.y = pad) empieza justo a la altura del borde
                // superior de la primera sección del menú lateral.
                y: side.y + 40 + Theme.spacing.xs - view.pad
                width: panel.width - x - Theme.spacing.sm
                height: panel.height - y - footer.height
                contentHeight: content.height + view.pad + Theme.spacing.xl
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                Column {
                    id: content
                    y: view.pad
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: (root.section === "fonts" || root.section === "clock" || root.section === "windows" || root.section === "desktop" || root.section === "dock" || root.section === "kde") ? view.width - 2 * Theme.spacing.xl : Math.min(1100, view.width - 2 * Theme.spacing.xl)
                    spacing: Theme.spacing.xl

                    // ---------- Vista previa ----------
                    SettingsPreview {
                        visible: root.section === "appearance" || root.section === "bar"
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, Math.round(view.height * 0.48 * 16 / 9))
                        height: Math.round(width * 9 / 16)
                        virtualWidth: 1280
                        design: SettingsPanel.design
                        position: SettingsPanel.position
                    }

                    // ---------- Vista previa del dock ----------
                    Loader {
                        active: SettingsPanel.shown && root.section === "dock"
                        visible: active
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width, Math.round(view.height * 0.48 * 16 / 9))
                        height: Math.round(width * 9 / 16)
                        sourceComponent: Component {
                            SettingsDockPreview {
                                anchors.fill: parent
                                virtualWidth: 1280
                            }
                        }
                    }

                    // ---------- Apariencia ----------
                    Column {
                        visible: root.section === "appearance"
                        width: parent.width
                        spacing: Theme.spacing.lg

                        SettingsChips {
                            title: "Motivo"
                            current: SettingsPanel.motif
                            options: [{ id: "ryu", label: "Ryu" }, { id: "pacman", label: "Pac-Man" }, { id: "dragon", label: "Dragón/RPG" }]
                            onPicked: id => SettingsPanel.stage("appearance.motif", id)
                        }
                        SettingsChips {
                            title: "Estilo"
                            current: SettingsPanel.surfaceStyle
                            options: [{ id: "glass", label: "Glass" }, { id: "modern", label: "Modern" }, { id: "transparent", label: "Transparent" }]
                            onPicked: id => {
                                SettingsPanel.stage("appearance.surfaceStyle", id);
                                SettingsPanel.stage("appearance.barOpacity", -1);
                            }
                        }
                        SettingsChips {
                            title: "Esquema matugen"
                            current: SettingsPanel.matugenScheme
                            options: [{ id: "vibrant", label: "Vibrant" }, { id: "tonal-spot", label: "Tonal spot" }, { id: "expressive", label: "Expressive" }, { id: "fidelity", label: "Fidelity" }, { id: "content", label: "Content" }]
                            onPicked: id => SettingsPanel.stage("appearance.matugenScheme", id)
                        }
                        SettingsSlider {
                            title: "Opacidad de paneles"
                            percent: SettingsPanel.panelOpacityPercent
                            // mínimo 40 % para que el panel siempre se lea
                            onPicked: v => SettingsPanel.stage("appearance.panelOpacity", Math.max(40, v))
                        }
                        SettingsSlider {
                            title: "Desenfoque"
                            percent: SettingsPanel.blurStrength
                            valueText: SettingsPanel.blurStrength === 0 ? "Apagado" : ""
                            onPicked: v => SettingsPanel.stage("appearance.blurStrength", v)
                        }
                        RyuText {
                            text: "Barras de nivel"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                        }
                        Row {
                            spacing: Theme.spacing.md
                            Repeater {
                                model: [{ id: "flame", label: "Llama" }, { id: "pulsar", label: "Pulsar" }, { id: "comet", label: "Cometa" }, { id: "standard", label: "Estándar" }]
                                SettingsStyleTile {
                                    required property var modelData
                                    width: (content.width - 3 * Theme.spacing.md) / 4
                                    label: modelData.label
                                    styleId: modelData.id
                                    active: SettingsPanel.levelBarStyle === modelData.id
                                    onPicked: SettingsPanel.stage("appearance.levelBarStyle", modelData.id)
                                }
                            }
                        }
                    }

                    // ---------- Barra ----------
                    Column {
                        visible: root.section === "bar"
                        width: parent.width
                        spacing: Theme.spacing.md

                        RyuText {
                            text: "Diseño"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                        }
                        Row {
                            spacing: Theme.spacing.md
                            Repeater {
                                model: [{ id: "ryuketsu", label: "Ryūketsu" }, { id: "nagare", label: "Nagare" }, { id: "shima", label: "Shima" }, { id: "tama", label: "Tama" }]
                                SettingsTile {
                                    required property var modelData
                                    width: (content.width - 3 * Theme.spacing.md) / 4
                                    label: modelData.label
                                    design: modelData.id
                                    position: SettingsPanel.position
                                    active: SettingsPanel.design === modelData.id
                                    onPicked: SettingsPanel.stage("bar.design", modelData.id)
                                }
                            }
                        }
                        RyuText {
                            text: "Posición"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                        }
                        Row {
                            spacing: Theme.spacing.md
                            Repeater {
                                model: [{ id: "top", label: "Arriba" }, { id: "bottom", label: "Abajo" }, { id: "left", label: "Izquierda" }, { id: "right", label: "Derecha" }]
                                SettingsTile {
                                    required property var modelData
                                    width: (content.width - 3 * Theme.spacing.md) / 4
                                    label: modelData.label
                                    design: SettingsPanel.design
                                    position: modelData.id
                                    active: SettingsPanel.position === modelData.id
                                    onPicked: SettingsPanel.stage("bar.position", modelData.id)
                                }
                            }
                        }

                        RyuText {
                            text: "Color"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                        }
                        SettingsSlider {
                            title: "Opacidad"
                            percent: SettingsPanel.barOpacityPercent
                            valueText: SettingsPanel.barOpacitySetting < 0 ? "Estilo" : ""
                            onPicked: v => SettingsPanel.stage("appearance.barOpacity", v)
                        }
                        SettingsSlider {
                            title: "Tinte"
                            percent: SettingsPanel.barTintPercent
                            onPicked: v => SettingsPanel.stage("appearance.barTintPercent", v)
                        }

                        RyuText {
                            text: "Medidas"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                        }
                        SettingsSlider {
                            title: "Altura"
                            from: 32
                            to: 64
                            unit: " px"
                            percent: SettingsPanel.barHeight
                            onPicked: v => SettingsPanel.stage("bar.height", v)
                        }
                        SettingsSlider {
                            title: "Íconos del motivo"
                            from: 16
                            to: 40
                            unit: " px"
                            percent: SettingsPanel.motifIconSize
                            onPicked: v => SettingsPanel.stage("bar.motifIconSize", v)
                        }
                        SettingsSlider {
                            title: "Íconos del sistema"
                            from: 16
                            to: 40
                            unit: " px"
                            percent: SettingsPanel.systemIconSize
                            onPicked: v => SettingsPanel.stage("bar.systemIconSize", v)
                        }
                        SettingsSlider {
                            title: "Grosor del marco"
                            from: 2
                            to: 12
                            unit: " px"
                            percent: SettingsPanel.frameThickness
                            onPicked: v => SettingsPanel.stage("bar.frameThickness", v)
                        }
                        SettingsSlider {
                            title: "Separación"
                            from: 0
                            to: 24
                            unit: " px"
                            percent: SettingsPanel.barGap
                            onPicked: v => SettingsPanel.stage("bar.gap", v)
                        }

                        RyuText {
                            text: "Escritorios"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                        }
                        SettingsSlider {
                            visible: SettingsPanel.wsScreens.length <= 1
                            title: "Cuántos se ven"
                            from: 1
                            to: 10
                            unit: ""
                            percent: SettingsPanel.wsAlwaysVisible
                            onPicked: v => SettingsPanel.stage("workspaces.alwaysVisible", v)
                        }
                        Repeater {
                            model: SettingsPanel.wsScreens.length > 1 ? SettingsPanel.wsScreens : []
                            SettingsSlider {
                                required property var modelData
                                title: modelData
                                from: 1
                                to: 10
                                unit: ""
                                percent: SettingsPanel.wsCount(modelData)
                                onPicked: v => SettingsPanel.stageWsCount(modelData, v)
                            }
                        }
                    }

                    // ---------- Textos ----------
                    Row {
                        visible: root.section === "fonts"
                        width: parent.width
                        spacing: Theme.spacing.xl

                        Column {
                            id: textControls
                            width: 560
                            spacing: Theme.spacing.lg

                            SettingsDropdown {
                                title: "Fuente"
                                current: SettingsPanel.textMode
                                options: [{ id: "ryu", label: "Tatsu" }, { id: "kde", label: "Seguir a KDE" }]
                                onPicked: id => SettingsPanel.stage("fonts.mode", id)
                            }
                            SettingsDropdown {
                                visible: SettingsPanel.textMode === "ryu"
                                title: "Tipo de letra"
                                current: SettingsPanel.textFamily
                                options: [{ id: "Space Grotesk", label: "Space Grotesk", font: "Space Grotesk" }, { id: "Outfit", label: "Outfit", font: "Outfit" }, { id: "Rubik", label: "Rubik", font: "Rubik" }, { id: "Inter", label: "Inter", font: "Inter" }]
                                onPicked: id => SettingsPanel.stage("fonts.ui", id)
                            }
                            RyuText {
                                visible: SettingsPanel.textMode === "kde"
                                // Empieza donde empieza la caja de la lista desplegable (170 px)
                                x: 170
                                width: parent.width - 170
                                wrapMode: Text.WordWrap
                                text: "Usa la fuente de KDE: " + Theme.kdeFamily + ". Si la cambias en KDE, aquí se actualiza sola."
                                color: Theme.surfaceVariantText
                                size: Theme.font.md
                            }
                            SettingsButton {
                                visible: SettingsPanel.textMode === "kde"
                                x: 170
                                label: "Abrir ajustes de KDE"
                                onClicked: root.openKde("kcm_fonts", kdeSlot)
                            }
                            SettingsSlider {
                                title: "Tamaño"
                                percent: Math.round((SettingsPanel.textScale - 80) * 2)
                                valueText: SettingsPanel.textScale + " %"
                                onPicked: v => SettingsPanel.stage("fonts.scale", 80 + Math.round(v / 2))
                            }
                            SettingsDropdown {
                                title: "Grosor"
                                current: SettingsPanel.textBold ? "on" : "off"
                                options: [{ id: "off", label: "Normal" }, { id: "on", label: "Negrita" }]
                                onPicked: id => SettingsPanel.stage("fonts.bold", id === "on")
                            }
                            SettingsDropdown {
                                title: "Estilo"
                                current: SettingsPanel.textItalic ? "on" : "off"
                                options: [{ id: "off", label: "Normal" }, { id: "on", label: "Cursiva" }]
                                onPicked: id => SettingsPanel.stage("fonts.italic", id === "on")
                            }
                            SettingsSlider {
                                title: "Espaciado"
                                percent: Math.round(SettingsPanel.textSpacing / 3 * 100)
                                valueText: SettingsPanel.textSpacing.toFixed(1) + " px"
                                onPicked: v => SettingsPanel.stage("fonts.spacing", Math.round(v * 0.3) / 10)
                            }
                        }

                        Item {
                            id: kdeSlot
                            // Espacio reservado a la derecha: las ventanas en miniatura y, en modo KDE,
                            // la ventana de ajustes de KDE se abre justo encima.
                            width: Math.max(480, parent.width - textControls.width - parent.spacing)
                            height: texts.height

                            SettingsTextWindows {
                                id: texts
                                width: kdeSlot.width
                            }
                        }
                    }

                    // ---------- Tiempo: reloj, calendario y clima ----------
                    Row {
                        visible: root.section === "clock"
                        width: parent.width
                        spacing: Theme.spacing.xl

                        Column {
                            id: timeControls
                            width: 560
                            spacing: Theme.spacing.lg

                            // Aviso local de la dirección iCal (si no parece válida)
                            property string icalLocalError: ""

                            // ¿Hay una ciudad elegida que todavía no se aplicó?
                            readonly property bool cityPending: SettingsPanel.draft["weather.city"] !== undefined

                            // Guarda la dirección iCal al instante (no depende de Aplicar)
                            function saveIcal() {
                                const u = icalField.text.trim();
                                if (!GoogleCalendar.validUrl(u)) {
                                    timeControls.icalLocalError = "La dirección no parece válida: debe empezar con https://calendar.google.com/calendar/ical/ y terminar en .ics";
                                    return;
                                }
                                timeControls.icalLocalError = "";
                                GoogleCalendar.saveUrl(u);
                            }

                            // Al terminar de guardar sin error, se limpia el campo (la dirección es secreta)
                            Connections {
                                target: GoogleCalendar
                                function onSavingChanged() {
                                    if (!GoogleCalendar.saving && GoogleCalendar.saveError === "") icalField.clear();
                                }
                            }

                            // Vista previa del clima de la ciudad elegida: al elegirla se guardan
                            // 4 datos seguidos en el borrador; el temporizador espera a que terminen.
                            Timer {
                                id: cityPreviewTimer
                                interval: 150
                                onTriggered: {
                                    if (SettingsPanel.draft["weather.city"] !== undefined)
                                        Weather.preview(SettingsPanel.weatherLatitude, SettingsPanel.weatherLongitude, SettingsPanel.weatherTimezone);
                                    else
                                        Weather.clearPreview();
                                }
                            }
                            Connections {
                                target: SettingsPanel
                                function onDraftChanged() { cityPreviewTimer.restart(); }
                            }

                            // ----- Reloj -----
                            RyuText {
                                text: "Reloj"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsDropdown {
                                title: "Formato de hora"
                                current: SettingsPanel.clockFormat
                                options: [{ id: "12h", label: "12 horas" }, { id: "24h", label: "24 horas" }]
                                onPicked: id => SettingsPanel.stage("clock.format", id)
                            }
                            SettingsDropdown {
                                title: "Cero inicial"
                                current: SettingsPanel.clockLeadingZero ? "on" : "off"
                                options: [{ id: "on", label: "Sí (09:47)" }, { id: "off", label: "No (9:47)" }]
                                onPicked: id => SettingsPanel.stage("clock.leadingZero", id === "on")
                            }
                            SettingsDropdown {
                                visible: SettingsPanel.clockFormat === "12h"
                                title: "Sufijo"
                                current: SettingsPanel.clockSuffix
                                options: [{ id: "off", label: "Oculto" }, { id: "a.m.", label: "a.m. / p.m." }, { id: "am", label: "am / pm" }, { id: "AM", label: "AM / PM" }]
                                onPicked: id => SettingsPanel.stage("clock.suffix", id)
                            }
                            SettingsDropdown {
                                title: "Año en la fecha"
                                current: SettingsPanel.clockShowYear ? "on" : "off"
                                options: [{ id: "off", label: "No" }, { id: "on", label: "Sí (Dom 22 Nov 2026)" }]
                                onPicked: id => SettingsPanel.stage("clock.showYear", id === "on")
                            }
                            SettingsDropdown {
                                title: "Fecha larga"
                                current: SettingsPanel.clockLongDate
                                options: [{ id: "hover", label: "Al pasar el mouse" }, { id: "click", label: "Al hacer clic" }, { id: "never", label: "Nunca" }]
                                onPicked: id => SettingsPanel.stage("clock.longDate", id)
                            }

                            // ----- Calendario -----
                            RyuText {
                                text: "Calendario"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsField {
                                id: icalField
                                title: "Dirección iCal"
                                placeholder: "Pega aquí la dirección secreta (.ics)"
                                onTextChanged: timeControls.icalLocalError = ""
                                onAccepted: timeControls.saveIcal()
                                onEscaped: root.toSidebar()
                            }
                            SettingsButton {
                                x: 170
                                label: GoogleCalendar.saving ? "Guardando…" : "Guardar"
                                enabled: !GoogleCalendar.saving && icalField.text.trim() !== ""
                                onClicked: timeControls.saveIcal()
                            }
                            RyuText {
                                x: 170
                                width: parent.width - 170
                                wrapMode: Text.WordWrap
                                text: timeControls.icalLocalError !== "" ? timeControls.icalLocalError
                                : GoogleCalendar.saveError !== "" ? GoogleCalendar.saveError
                                : !GoogleCalendar.configured ? "Sin dirección guardada."
                                : GoogleCalendar.error !== "" ? "Guardada, pero la descarga falló: " + GoogleCalendar.error
                                : GoogleCalendar.loaded ? "Conectado · " + GoogleCalendar.eventCount + " eventos."
                                : "Descargando…"
                                color: (timeControls.icalLocalError !== "" || GoogleCalendar.saveError !== "" || (GoogleCalendar.configured && GoogleCalendar.error !== ""))
                                ? Theme.error : Theme.surfaceVariantText
                                size: Theme.font.sm
                            }
                            RyuText {
                                x: 170
                                width: parent.width - 170
                                wrapMode: Text.WordWrap
                                text: "La encuentras en Google Calendar → Configuración → tu calendario → Integrar el calendario (dirección secreta en formato iCal)."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }

                            // ----- Clima -----
                            RyuText {
                                text: "Clima"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            RyuText {
                                text: "Ciudad: " + SettingsPanel.weatherCity
                                + (timeControls.cityPending ? "  (sin aplicar)" : "")
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            SettingsField {
                                id: cityField
                                title: "Buscar ciudad"
                                placeholder: "Escribe el nombre y pulsa Enter"
                                onAccepted: Weather.search(cityField.text)
                                onEscaped: root.toSidebar()
                            }
                            RyuText {
                                visible: Weather.searching || Weather.searchError !== ""
                                x: 170
                                width: parent.width - 170
                                wrapMode: Text.WordWrap
                                text: Weather.searching ? "Buscando…" : Weather.searchError
                                color: Weather.searching ? Theme.surfaceVariantText : Theme.error
                                size: Theme.font.sm
                            }
                            Column {
                                x: 170
                                spacing: Theme.spacing.xs
                                visible: Weather.results.length > 0

                                Repeater {
                                    model: Weather.results

                                    SettingsButton {
                                        required property var modelData
                                        label: modelData.label
                                        onClicked: {
                                            SettingsPanel.stageCity(modelData);
                                            Weather.clearSearch();
                                            cityField.clear();
                                        }
                                    }
                                }
                            }
                        }

                        // ----- Vistas previas (con el borrador): reloj y clima -----
                        Item {
                            id: timeSlot
                            width: Math.max(300, parent.width - timeControls.width - parent.spacing)
                            height: clockPreview.height

                            Column {
                                id: clockPreview
                                // Sangría de los textos: arrancan alineados con el interior de la caja
                                readonly property int previewIndent: Theme.spacing.md
                                width: parent.width
                                spacing: Theme.spacing.xl

                                RyuText {
                                    x: clockPreview.previewIndent
                                    text: "Vista previa del reloj"
                                    color: Theme.surfaceText
                                    size: Theme.font.lg
                                    weight: Theme.font.bold
                                }

                                Repeater {
                                    model: [{ label: "En reposo", long: false }, { label: "Con la fecha larga", long: true }]

                                    Column {
                                        required property var modelData
                                        width: clockPreview.width
                                        spacing: Theme.spacing.md

                                        RyuText {
                                            x: clockPreview.previewIndent
                                            text: modelData.label
                                            color: Theme.surfaceVariantText
                                            size: Theme.font.md
                                        }
                                        Rectangle {
                                            width: parent.width
                                            height: 64
                                            radius: Theme.radius.lg
                                            color: SettingsPanel.barColor
                                            border.width: 1
                                            border.color: Theme.alpha(Theme.primary, 0.4)

                                            Clock {
                                                anchors.centerIn: parent
                                                enabled: false
                                                pinned: modelData.long
                                                open: modelData.long
                                                optFormat: SettingsPanel.clockFormat
                                                optLeadingZero: SettingsPanel.clockLeadingZero
                                                optSuffix: SettingsPanel.clockSuffix
                                                optShowYear: SettingsPanel.clockShowYear
                                                optLongDate: SettingsPanel.clockLongDate
                                            }
                                        }
                                    }
                                }

                                // Clima de la ciudad elegida (el real cambia con Aplicar)
                                Column {
                                    visible: timeControls.cityPending
                                    width: clockPreview.width
                                    spacing: Theme.spacing.md

                                    RyuText {
                                        x: clockPreview.previewIndent
                                        text: "Clima de " + SettingsPanel.weatherCity + " (sin aplicar)"
                                        color: Theme.surfaceVariantText
                                        size: Theme.font.md
                                    }
                                    Rectangle {
                                        width: parent.width
                                        height: Math.max(64, weatherText.implicitHeight + 2 * Theme.spacing.md)
                                        radius: Theme.radius.lg
                                        color: SettingsPanel.barColor
                                        border.width: 1
                                        border.color: Theme.alpha(Theme.primary, 0.4)

                                        RyuText {
                                            id: weatherText
                                            anchors.centerIn: parent
                                            width: parent.width - 2 * Theme.spacing.md
                                            horizontalAlignment: Text.AlignHCenter
                                            wrapMode: Text.WordWrap
                                            text: Weather.previewError !== "" ? Weather.previewError
                                            : Weather.previewLoading ? "Cargando el clima…"
                                            : Weather.previewTemp + "° · " + Weather.previewDescription
                                            + " · máx " + Weather.previewMax + "° / mín " + Weather.previewMin + "°"
                                            color: Weather.previewError !== "" ? Theme.error : Theme.surfaceText
                                            size: Theme.font.md
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // ---------- Dock ----------
                    Column {
                        visible: root.section === "dock"
                        width: parent.width
                        spacing: Theme.spacing.md

                        RyuText {
                            text: "Tana Dock"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                            weight: Theme.font.bold
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Mostrar el dock"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockShow
                                onToggled: SettingsPanel.stage("dock.show", !SettingsPanel.dockShow)
                            }
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Botón de ajustes"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockSettingsButton
                                onToggled: SettingsPanel.stage("dock.settingsButton", !SettingsPanel.dockSettingsButton)
                            }
                        }
                        RyuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Logo de Tatsu al final del dock que abre este panel."
                            color: Theme.surfaceVariantText
                            size: Theme.font.sm
                        }
                        SettingsDropdown {
                            title: "Posición"
                            current: SettingsPanel.dockPosition
                            options: [{ id: "left", label: "Izquierda" }, { id: "right", label: "Derecha" }, { id: "top", label: "Arriba" }, { id: "bottom", label: "Abajo" }]
                            onPicked: id => SettingsPanel.stage("dock.position", id)
                        }
                        SettingsDropdown {
                            title: "Alineación"
                            current: SettingsPanel.dockAlignmentEff
                            options: (SettingsPanel.dockPosition === "top" || SettingsPanel.dockPosition === "bottom") ? [{ id: "start", label: "Inicio" }] : (SettingsPanel.dockPosition === "right" ? [{ id: "start", label: "Inicio" }, { id: "end", label: "Final" }] : [{ id: "start", label: "Inicio" }, { id: "center", label: "Centro" }, { id: "end", label: "Final" }])
                            onPicked: id => SettingsPanel.stage("dock.alignment", id)
                        }
                        RyuText {
                            text: "Medidas"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                            weight: Theme.font.bold
                        }
                        SettingsSlider {
                            title: "Íconos"
                            from: 24
                            to: 72
                            unit: " px"
                            percent: SettingsPanel.dockIconSize
                            onPicked: v => SettingsPanel.stage("dock.iconSize", v)
                        }
                        SettingsSlider {
                            title: "Separación"
                            from: 0
                            to: 24
                            unit: " px"
                            percent: SettingsPanel.dockItemSpacing
                            onPicked: v => SettingsPanel.stage("dock.itemSpacing", v)
                        }
                        SettingsSlider {
                            title: "Relleno"
                            from: 0
                            to: 24
                            unit: " px"
                            percent: SettingsPanel.dockPadding
                            onPicked: v => SettingsPanel.stage("dock.padding", v)
                        }
                        SettingsSlider {
                            title: "Margen"
                            from: 0
                            to: 40
                            unit: " px"
                            percent: SettingsPanel.dockMargin
                            onPicked: v => SettingsPanel.stage("dock.margin", v)
                        }
                        SettingsSlider {
                            title: "Ampliación"
                            from: 100
                            to: 200
                            unit: " %"
                            percent: SettingsPanel.dockMagnify
                            onPicked: v => SettingsPanel.stage("dock.magnify", v)
                        }
                        RyuText {
                            text: "Aspecto"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                            weight: Theme.font.bold
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Fondo"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockShowBackground
                                onToggled: SettingsPanel.stage("dock.showBackground", !SettingsPanel.dockShowBackground)
                            }
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Marco"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockShowBorder
                                onToggled: SettingsPanel.stage("dock.showBorder", !SettingsPanel.dockShowBorder)
                            }
                        }
                        SettingsDropdown {
                            title: "Indicador"
                            current: SettingsPanel.dockIndicator
                            options: [{ id: "line", label: "Línea" }, { id: "dot", label: "Círculo" }]
                            onPicked: id => SettingsPanel.stage("dock.indicator", id)
                        }
                        SettingsDropdown {
                            title: "Animación al abrir"
                            current: SettingsPanel.dockLaunchStyle
                            options: [{ id: "wiggle", label: "Balanceo" }, { id: "bounce", label: "Salto" }, { id: "pulse", label: "Pulso" }, { id: "none", label: "Ninguna" }]
                            onPicked: id => SettingsPanel.stage("dock.launchStyle", id)
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Humo al quitar"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockPoof
                                onToggled: SettingsPanel.stage("dock.poof", !SettingsPanel.dockPoof)
                            }
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Nombres"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockShowLabels
                                onToggled: SettingsPanel.stage("dock.showLabels", !SettingsPanel.dockShowLabels)
                            }
                        }
                        RyuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Muestra el nombre de la app al pasar el mouse."
                            color: Theme.surfaceVariantText
                            size: Theme.font.sm
                        }
                        RyuText {
                            text: "Comportamiento"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                            weight: Theme.font.bold
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Autoocultar"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockAutoHide
                                onToggled: SettingsPanel.stage("dock.autoHide", !SettingsPanel.dockAutoHide)
                            }
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Ocultar en Gaming"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockHideInGaming
                                onToggled: SettingsPanel.stage("dock.hideInGaming", !SettingsPanel.dockHideInGaming)
                            }
                        }
                        Item {
                            width: parent.width
                            height: 34
                            RyuText {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Reservar espacio"
                                color: Theme.surfaceText
                                size: Theme.font.md
                            }
                            RyuSwitch {
                                x: 170
                                anchors.verticalCenter: parent.verticalCenter
                                checked: SettingsPanel.dockReserveSpace
                                onToggled: SettingsPanel.stage("dock.reserveSpace", !SettingsPanel.dockReserveSpace)
                            }
                        }
                        RyuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            text: "Empuja las ventanas para que no queden debajo del dock."
                            color: Theme.surfaceVariantText
                            size: Theme.font.sm
                        }
                    }

                    // ---------- Ventanas y avisos ----------
                    Row {
                        visible: root.section === "windows"
                        width: parent.width
                        spacing: Theme.spacing.xl

                        Column {
                            id: windowControls
                            width: 560
                            spacing: Theme.spacing.lg

                            // ----- Borde de la ventana activa -----
                            RyuText {
                                text: "Ventanas"
                                height: 38
                                verticalAlignment: Text.AlignVCenter
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsSlider {
                                title: "Grosor del borde"
                                from: 0
                                to: 8
                                unit: " px"
                                percent: SettingsPanel.windowBorder
                                valueText: SettingsPanel.windowBorder === 0 ? "Apagado" : ""
                                onPicked: v => SettingsPanel.stage("windows.borderWidth", v)
                            }
                            RyuText {
                                x: 170 + Theme.spacing.xs
                                width: parent.width - x
                                wrapMode: Text.WordWrap
                                text: "Borde de color de la ventana activa."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }

                            Item { width: 1; height: Theme.spacing.xs }

                            // ----- Animaciones (las maneja KDE) -----
                            RyuText {
                                text: "Animaciones"
                                height: 38
                                verticalAlignment: Text.AlignVCenter
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsButton {
                                x: 170
                                label: "Efectos de escritorio"
                                width: speedBtn.width
                                onClicked: root.openKde("kcm_kwin_effects", windowSlot)
                            }
                            SettingsButton {
                                x: 170
                                id: speedBtn
                                label: "Velocidad de animaciones"
                                onClicked: root.openKde("kcm_animations", windowSlot)
                            }
                            RyuText {
                                x: 170
                                width: parent.width - 170
                                wrapMode: Text.WordWrap
                                text: "Abrir, cerrar y minimizar ventanas se elige en KDE. Cada botón abre directo ese módulo."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }

                            Item { width: 1; height: Theme.spacing.xs }

                            // ----- Notificaciones -----
                            RyuText {
                                text: "Notificaciones"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsChips {
                                enterToggles: true
                                title: "No molestar"
                                groupWidth: speedBtn.width
                                options: [{ id: "off", label: "Apagado" }, { id: "on", label: "Encendido" }]
                                current: Notifications.dnd ? "on" : "off"
                                onPicked: choice => Notifications.setDnd(choice === "on")
                            }
                            RyuText {
                                x: 170 + Theme.spacing.xs
                                width: parent.width - x
                                wrapMode: Text.WordWrap
                                text: "Sin globos salvo los urgentes; todo queda en el historial. Actúa al instante."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }
                            SettingsDropdown {
                                title: "Duración del globo"
                                boxWidth: speedBtn.width
                                current: String(SettingsPanel.notifTimeout)
                                options: [{ id: "3", label: "3 s" }, { id: "5", label: "5 s" }, { id: "6", label: "6 s" }, { id: "8", label: "8 s" }, { id: "10", label: "10 s" }, { id: "15", label: "15 s" }]
                                onPicked: id => SettingsPanel.stage("notifications.timeout", parseInt(id))
                            }
                            RyuText {
                                x: 170 + Theme.spacing.xs
                                width: parent.width - x
                                wrapMode: Text.WordWrap
                                text: "Las urgentes se quedan hasta que las cierres."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }

                            Item { width: 1; height: Theme.spacing.xs }

                            // ----- Avisos de volumen y brillo -----
                            RyuText {
                                text: "Avisos de volumen y brillo"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsDropdown {
                                title: "Duración"
                                boxWidth: speedBtn.width
                                current: String(SettingsPanel.osdHideDelay)
                                options: [{ id: "1", label: "1 s" }, { id: "2", label: "2 s" }, { id: "3", label: "3 s" }, { id: "4", label: "4 s" }, { id: "5", label: "5 s" }]
                                onPicked: id => SettingsPanel.stage("osd.hideDelay", parseInt(id))
                            }
                            RyuText {
                                x: 170 + Theme.spacing.xs
                                width: parent.width - x
                                wrapMode: Text.WordWrap
                                text: "Cuánto tiempo se queda el aviso al cambiar el volumen, el micrófono o el brillo."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }
                        }

                        Item {
                            id: windowSlot
                            // Espacio reservado a la derecha: ahí se abre la ventana de KDE
                            width: Math.max(480, parent.width - windowControls.width - parent.spacing)
                            height: windowControls.height
                        }
                    }

                    // ---------- Escritorio ----------
                    Row {
                        visible: root.section === "desktop"
                        width: parent.width
                        spacing: Theme.spacing.xl

                        Column {
                            id: desktopControls
                            width: 560
                            spacing: Theme.spacing.lg
                            RyuText {
                                text: "Lanzador"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsDropdown {
                                title: "Diseño"
                                boxWidth: 300
                                current: SettingsPanel.launcherStyle
                                options: [{ id: "rings", label: "Anillos" }, { id: "grid", label: "Cuadrícula" }, { id: "wheel", label: "Nodos" }]
                                onPicked: id => SettingsPanel.stage("desktop.launcherStyle", id)
                            }
                            RyuText {
                                x: 170 + Theme.spacing.xs
                                width: parent.width - x
                                wrapMode: Text.WordWrap
                                text: "Se abre con Super+Space."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }
                            Item { width: 1; height: Theme.spacing.xs }
                            RyuText {
                                text: "Selector de fondos"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsDropdown {
                                title: "Diseño"
                                boxWidth: 300
                                current: SettingsPanel.wallpaperDesign
                                options: [{ id: "hive", label: "Hachinosu" }, { id: "gallery", label: "Garō" }, { id: "slices", label: "Sensu" }, { id: "film", label: "Emaki" }]
                                onPicked: id => SettingsPanel.stage("desktop.wallpaperDesign", id)
                            }
                            RyuText {
                                x: 170 + Theme.spacing.xs
                                width: parent.width - x
                                wrapMode: Text.WordWrap
                                text: "Se abre con Super+Ctrl+W."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }
                            Item { width: 1; height: Theme.spacing.xs }
                            RyuText {
                                text: "Pantallas"
                                color: Theme.surfaceText
                                size: Theme.font.lg
                                weight: Theme.font.bold
                            }
                            SettingsButton {
                                x: 170
                                label: "Abrir ajustes de pantallas de KDE"
                                onClicked: root.openKde("kcm_kscreen", deskSlot)
                            }
                            RyuText {
                                x: 170 + Theme.spacing.xs
                                width: parent.width - x
                                wrapMode: Text.WordWrap
                                text: "La escala de cada monitor se elige en KDE. El botón abre directo ese módulo."
                                color: Theme.surfaceVariantText
                                size: Theme.font.sm
                            }
                        }

                        Item {
                            id: deskSlot
                            width: Math.max(480, parent.width - desktopControls.width - parent.spacing)
                            height: Math.max(desktopControls.height, deskPreviews.height)

                            Column {
                                id: deskPreviews
                                width: Math.min(deskSlot.width, 560)
                                spacing: Theme.spacing.md
                                RyuText {
                                    text: "Lanzador"
                                    color: Theme.surfaceText
                                    size: Theme.font.md
                                }
                                Rectangle {
                                    width: parent.width
                                    height: width * 9 / 16
                                    radius: Theme.radius.lg
                                    color: Theme.alpha(Theme.primary, 0.06)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.primary, 0.25)
                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        source: "file://" + Quickshell.shellDir + "/assets/previews/launcher-" + SettingsPanel.launcherStyle + ".jpg"
                                    }
                                }
                                Item { width: 1; height: Theme.spacing.md }
                                RyuText {
                                    text: "Selector de fondos"
                                    color: Theme.surfaceText
                                    size: Theme.font.md
                                }
                                Rectangle {
                                    width: parent.width
                                    height: width * 9 / 16
                                    radius: Theme.radius.lg
                                    color: Theme.alpha(Theme.primary, 0.06)
                                    border.width: 1
                                    border.color: Theme.alpha(Theme.primary, 0.25)
                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        source: "file://" + Quickshell.shellDir + "/assets/previews/wallpaper-" + SettingsPanel.wallpaperDesign + ".jpg"
                                    }
                                }
                            }
                        }
                    }

                    Column {
                        visible: root.section === "kde"
                        width: parent.width
                        spacing: Theme.spacing.md

                        SettingsButton {
                            x: 0
                            label: "Preferencias KDE"
                            onClicked: root.openKde("systemsettings", kdeFull)
                        }
                        RyuText {
                            x: Theme.spacing.xs
                            width: parent.width - x
                            wrapMode: Text.WordWrap
                            text: "Abre las Preferencias del sistema de KDE en este espacio."
                            color: Theme.surfaceVariantText
                            size: Theme.font.sm
                        }
                    }

                    SettingsToggles {
                        visible: root.section === "toggles"
                    }

                    SettingsGaming {
                        visible: root.section === "gaming"
                    }

                    RyuText {
                        visible: root.section !== "fonts" && root.section !== "appearance" && root.section !== "bar" && root.section !== "clock" && root.section !== "windows" && root.section !== "toggles" && root.section !== "desktop" && root.section !== "dock" && root.section !== "kde" && root.section !== "gaming"
                        text: "Esta sección llega en un próximo paso."
                        color: Theme.surfaceVariantText
                        size: Theme.font.md
                    }
                }
            }

            Text {
                // Queda dentro del área que tapa la ventana de KDE
                // (kdeMargin + sm desde el borde de arriba y el derecho).
                // Esa distancia (edge) es la referencia de márgenes del panel.
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: root.edge
                anchors.rightMargin: root.edge
                text: "✕"
                color: close.containsMouse ? Theme.primary : Theme.surfaceVariantText
                font.pixelSize: Theme.font.lg

                MouseArea {
                    id: close
                    anchors.fill: parent
                    anchors.margins: -6
                    enabled: !root.kdeOpen
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: SettingsPanel.requestClose()
                }
            }

            // ---------- Botones ----------
            Item {
                id: footer
                readonly property bool saves: root.section === "fonts" || root.section === "appearance" || root.section === "bar" || root.section === "clock" || root.section === "windows" || root.section === "desktop"
                x: side.x + side.width + Theme.spacing.lg + 1
                y: panel.height - height
                width: panel.width - x
                height: 64

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.alpha(Theme.primary, 0.35)
                }

                Row {
                    x: Theme.spacing.lg
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.spacing.sm

                    SettingsButton {
                        label: "Ayuda"
                        onClicked: SettingsPanel.helping = true
                    }
                    SettingsButton {
                        visible: footer.saves
                        label: "Descartar"
                        enabled: SettingsPanel.dirty
                        onClicked: SettingsPanel.discard()
                    }
                    SettingsButton {
                        visible: footer.saves
                        label: "Predeterminados"
                        onClicked: SettingsPanel.defaults()
                    }
                }

                SettingsButton {
                    visible: footer.saves || SettingsPanel.dirty
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacing.lg
                    anchors.verticalCenter: parent.verticalCenter
                    label: "Aplicar"
                    primary: true
                    enabled: SettingsPanel.dirty
                    onClicked: SettingsPanel.apply()
                }
            }

            // ---------- Aviso al cerrar / Ayuda ----------
            Rectangle {
                anchors.fill: parent
                radius: panel.radius
                visible: SettingsPanel.asking || SettingsPanel.helping
                color: Theme.alpha(Theme.shadow, 0.55)

                MouseArea { anchors.fill: parent; hoverEnabled: true }

                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(620, parent.width - 48)
                    height: dialog.height + 2 * Theme.spacing.xl
                    radius: Theme.radius.xl
                    color: Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: Theme.primary

                    Column {
                        id: dialog
                        x: Theme.spacing.xl
                        y: Theme.spacing.xl
                        width: parent.width - 2 * Theme.spacing.xl
                        spacing: Theme.spacing.lg

                        RyuText {
                            width: parent.width
                            text: SettingsPanel.asking ? "Hay cambios sin aplicar" : "Ayuda"
                            color: Theme.surfaceText
                            size: Theme.font.lg
                            weight: Theme.font.bold
                        }
                        RyuText {
                            width: parent.width
                            wrapMode: Text.WordWrap
                            lineHeight: 1.3
                            text: SettingsPanel.asking ? "¿Qué quieres hacer con los cambios?"
                            : (root.help[root.section] ?? "") + root.help.general
                            color: Theme.surfaceText
                            size: Theme.font.md
                        }
                        RyuText {
                            visible: !SettingsPanel.asking
                            width: parent.width
                            wrapMode: Text.WrapAnywhere
                            lineHeight: 1.3
                            text: "Repositorio de Tatsu:\n" + root.repo
                            color: Theme.primary
                            size: Theme.font.md

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.openLink(root.repo)
                            }
                        }
                        Row {
                            anchors.right: parent.right
                            spacing: Theme.spacing.sm

                            // Los botones de la ventana no entran en la lista del teclado
                            // (kbNav: false): los maneja el Keys.onPressed de arriba.
                            SettingsButton {
                                visible: !SettingsPanel.asking
                                kbNav: false
                                label: "Reportar o comentar"
                                marked: SettingsPanel.helping && root.helpIndex === 0
                                onClicked: root.openLink(root.repo + "/issues/new")
                            }

                            SettingsButton {
                                visible: SettingsPanel.asking
                                kbNav: false
                                label: "Cancelar"
                                marked: root.askIndex === 0
                                onClicked: root.askAction(0)
                            }
                            SettingsButton {
                                visible: SettingsPanel.asking
                                kbNav: false
                                label: "Descartar"
                                marked: root.askIndex === 1
                                onClicked: root.askAction(1)
                            }
                            SettingsButton {
                                visible: SettingsPanel.asking
                                kbNav: false
                                label: "Aplicar"
                                primary: true
                                marked: root.askIndex === 2
                                onClicked: root.askAction(2)
                            }
                            SettingsButton {
                                visible: !SettingsPanel.asking
                                kbNav: false
                                label: "Entendido"
                                primary: true
                                marked: SettingsPanel.helping && root.helpIndex === 1
                                onClicked: SettingsPanel.helping = false
                            }
                        }
                    }
                }
            }
        }
    }
}
