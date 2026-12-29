import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import Quickshell.Bluetooth
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Indicadores del sistema
//  [Bandeja · Campana] · Pulso · Volumen · Bluetooth · Red ·
//  [Mouse] · Logo
//  Fila en barras horizontales, columna en las verticales.
//
//  Grupo inicial (bandeja + campana): van juntos (solo los 4 px
//  de la flecha) y separados de Pulso leadGap px extra.
//  No son pestañas: en Ryūketsu, al abrirse el menú, siguen
//  visibles y se corren hacia el inicio de la barra
//  (leadShift), empujados por las pestañas.
//
//  Campana (4.17): un poco más pequeña que los demás íconos
//  (bellSize), porque es un ícono relleno y se ve más pesada.
//    mouse encima   → abre el historial (se cierra al salir)
//    clic           → historial fijo hasta otro clic
//    clic derecho   → No molestar (campana tachada)
//    punto que late → hay notificaciones sin ver (color de error)
//
//  Mouse (4.6): batería del ATTACK SHARK X3. Solo aparece
//  cuando importa (MouseBattery.showInBar), abriéndose desde
//  el borde, separado del logo mouseGap px extra:
//    ≤ 20 %         → color de error con latido suave
//    ≤ 10 %         → latido más rápido
//    cargando       → el color sube por dentro del ícono
//    recién cargado → 3 s parpadeando en verde, 2 s verde fijo
//                     que se apaga, y se recoge (5 s en total)
//
//  Al pasar el mouse por un ícono se emite
//  iconHovered("pul" | "vol" | "bt" | "net").
//  hoveredKey / iconsHovered dicen si el mouse sigue encima
//  de alguno de los 4 (el logo no cuenta).
//  Ryūketsu: la barra los esconde (collapsed) y dibuja las
//  pestañas en su lugar.
//  Diseños flotantes (Nagare, Shima, Tama): sale un panel aparte y los
//  íconos conservan sus acciones:
//    Pulso      clic  → Monitor del sistema de KDE
//    Volumen    rueda → sube/baja 5 %   ·  clic → silencio
//    Bluetooth  clic  → ajustes de Bluetooth de KDE
//    Red        clic  → ajustes de red de KDE
//  Logo: clic → Ajustes de Tatsu
// ============================================================

Grid {
    id: root

    property bool vertical: false
    property bool collapsed: false          // íconos escondidos (menú abierto)
    property real leadShift: 0              // corrimiento del grupo inicial (≤ 0)
    readonly property int leadGap: 10       // separación extra entre campana y Pulso
    readonly property int mouseGap: 8       // separación extra entre mouse y logo
    readonly property int bellSize: Theme.size.systemIcon - 7   // tamaño de la campana
    signal iconHovered(string key)

    property string hoveredKey: ""
    readonly property bool iconsHovered: root.hoveredKey !== ""

    readonly property Item logoItem: logo
    readonly property Item powerItem: power

    // Final de la campana (sin el corrimiento), medido dentro de los indicadores
    readonly property real leadEnd: root.vertical ? lead.y + bell.y + bell.height
                                                  : lead.x + bell.x + bell.width

    rows: root.vertical ? -1 : 1
    columns: root.vertical ? 1 : -1
    spacing: Theme.spacing.md
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter

    // ---------- Volumen (PipeWire) ----------
    readonly property PwNode sink: Pipewire.defaultAudioSink

    PwObjectTracker {
        objects: [root.sink]
    }

    readonly property bool sinkReady: root.sink !== null && root.sink.audio !== null
    readonly property real volume: root.sinkReady ? root.sink.audio.volume : 0
    readonly property bool muted: root.sinkReady ? root.sink.audio.muted : true

    readonly property int volumeGlyph: {
        if (!root.sinkReady || root.muted || root.volume <= 0) return 0xF0581;  // silencio
        if (root.volume < 0.34) return 0xF057F;                                 // bajo
        if (root.volume < 0.67) return 0xF0580;                                 // medio
        return 0xF057E;                                                         // alto
    }

    function changeVolume(step) {
        if (!root.sinkReady) return;
        const v = Math.max(0, Math.min(1, root.sink.audio.volume + step));
        root.sink.audio.volume = Math.round(v * 100) / 100;
        if (v > 0 && root.sink.audio.muted) root.sink.audio.muted = false;
    }

    function toggleMute() {
        if (root.sinkReady) root.sink.audio.muted = !root.sink.audio.muted;
    }

    // ---------- Bluetooth ----------
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btOn: root.adapter !== null && root.adapter.enabled
    readonly property bool btConnected: {
        if (!root.btOn) return false;
        const list = Bluetooth.devices.values;
        for (let i = 0; i < list.length; i++) {
            if (list[i].connected) return true;
        }
        return false;
    }

    readonly property int btGlyph: !root.btOn ? 0xF00B2          // apagado
                                 : root.btConnected ? 0xF00B1    // conectado
                                 : 0xF00AF                       // encendido

    // ---------- Red ----------
    readonly property int netGlyph: Network.wiredConnected ? 0xF0317    // cable
                                  : Network.wifiConnected ? 0xF05A9     // Wi-Fi
                                  : 0xF0319                             // sin conexión

    // ---------- Sistema (pulso) ----------
    readonly property int sensorsGlyph: 0xF0430

    // ---------- Mouse ----------
    readonly property int mouseGlyph: 0xF037D

    // ---------- Logo ----------
    readonly property string logoPath: "file://" + Quickshell.shellDir + "/assets/logo/ryu-logo.png"
    readonly property int boxSize: Theme.size.systemIcon + 4

    // ---------- Ícono base (clic, rueda, aviso y efecto al pasar) ----------
    component SysIcon: Item {
        id: icon

        property string key: ""
        property int glyph: 0
        property bool active: true
        signal clicked()
        signal wheelUp()
        signal wheelDown()

        width: Theme.size.systemIcon + 4
        height: Theme.size.systemIcon + 4

        opacity: root.collapsed ? 0 : 1
        enabled: !root.collapsed
        Behavior on opacity {
            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
        }

        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(icon.glyph)
            font.family: Theme.font.icons
            font.pixelSize: Theme.size.systemIcon
            color: icon.active ? Theme.primary : Theme.alpha(Theme.outline, 0.7)
            scale: area.pressed ? 0.88 : (area.containsMouse ? 1.1 : 1.0)

            Behavior on color {
                ColorAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
            }
            Behavior on scale {
                NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
            }
        }

        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onContainsMouseChanged: {
                if (containsMouse) {
                    root.hoveredKey = icon.key;
                    root.iconHovered(icon.key);
                } else if (root.hoveredKey === icon.key) {
                    root.hoveredKey = "";
                }
            }
            onClicked: icon.clicked()
            onWheel: wheel => {
                if (wheel.angleDelta.y > 0) icon.wheelUp();
                else if (wheel.angleDelta.y < 0) icon.wheelDown();
            }
        }
    }

    // ---------- Grupo inicial: bandeja + campana ----------
    Grid {
        id: lead

        rows: root.vertical ? -1 : 1
        columns: root.vertical ? 1 : -1
        spacing: 0
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        rightPadding: root.vertical ? 0 : root.leadGap
        bottomPadding: root.vertical ? root.leadGap : 0

        transform: Translate {
            x: root.vertical ? 0 : root.leadShift
            y: root.vertical ? root.leadShift : 0
        }

        // Bandeja (cajón)
        SystemTray {
            vertical: root.vertical
            collapsed: false
        }

        // Campana (notificaciones)
        Item {
            id: bell
            width: root.bellSize + 4
            height: root.bellSize + 4

            Text {
                anchors.centerIn: parent
                text: String.fromCodePoint(Notifications.dnd ? 0xF009B : 0xF009A)
                font.family: Theme.font.icons
                font.pixelSize: root.bellSize
                color: Notifications.dnd ? Theme.alpha(Theme.outline, 0.7) : Theme.primary
                scale: bellMouse.pressed ? 0.88
                     : (bellMouse.containsMouse || Notifications.historyPinned ? 1.1 : 1.0)

                Behavior on color {
                    ColorAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
                }
                Behavior on scale {
                    NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
                }
            }

            // Aviso: punto con latido suave (color de error de matugen)
            Item {
                visible: Notifications.unread
                width: 6
                height: 6
                x: parent.width - width - 2
                y: 2

                Rectangle {
                    id: halo
                    anchors.centerIn: parent
                    width: 6
                    height: 6
                    radius: 3
                    color: Theme.error

                    property real t: 0
                    scale: 1 + halo.t * 1.4
                    opacity: 0.6 * (1 - halo.t)

                    // Late 3 veces con cada aviso nuevo; luego queda el punto fijo (5.7)
                    NumberAnimation {
                        id: haloAnim
                        target: halo
                        property: "t"
                        from: 0
                        to: 1
                        duration: 3000
                        loops: 3
                        easing.type: Easing.OutCubic
                    }
                    function beat() {
                        if (Notifications.unread) haloAnim.restart();
                        else haloAnim.stop();
                    }
                    Connections {
                        target: Notifications
                        function onUnreadChanged() { halo.beat(); }
                        function onHistoryChanged() { halo.beat(); }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 3
                    color: Theme.error
                }
            }

            MouseArea {
                id: bellMouse

                // Aro visible mientras el panel esta fijo (clic en la campana)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -4
                    radius: Math.min(width, height) / 2
                    color: Theme.alpha(Theme.primary, 0.18)
                    border.width: 1
                    border.color: Theme.primary
                    opacity: Notifications.historyPinned ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.anim.fast }
                    }
                }
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onContainsMouseChanged: Notifications.bellHovered = containsMouse
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton)
                        Notifications.toggleDnd();
                    else
                        Notifications.toggleHistory();
                }
            }
        }
    }

    // ---------- Íconos ----------
    SysIcon {
        key: "pul"
        glyph: root.sensorsGlyph
        onClicked: Apps.run(["plasma-systemmonitor"], "org.kde.plasma-systemmonitor")
    }

    SysIcon {
        key: "vol"
        glyph: root.volumeGlyph
        active: root.sinkReady && !root.muted
        onClicked: root.toggleMute()
        onWheelUp: root.changeVolume(0.05)
        onWheelDown: root.changeVolume(-0.05)
    }

    SysIcon {
        key: "bt"
        glyph: root.btGlyph
        active: root.btOn
        onClicked: Apps.run(["kcmshell6", "kcm_bluetooth"], "kcm_bluetooth")
    }

    SysIcon {
        key: "net"
        glyph: root.netGlyph
        active: Network.online
        onClicked: Apps.run(["kcmshell6", "kcm_networkmanagement"], "kcm_networkmanagement")
    }

    // ---------- Batería del mouse (4.6): solo cuando importa ----------
    Item {
        id: mouseBat

        // 0 = escondido, 1 = abierto (se abre desde el borde)
        property real reveal: MouseBattery.showInBar ? 1 : 0
        Behavior on reveal {
            NumberAnimation { duration: 450; easing.type: Easing.OutCubic }
        }

        // Se desvanece como los demás cuando el menú está abierto
        property real shown: root.collapsed ? 0 : 1
        Behavior on shown {
            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
        }

        readonly property color tint: MouseBattery.low ? Theme.error : Theme.primary
        // Color con el verde del destello encima (flash 0..1)
        readonly property color shownColor: Qt.tint(mouseBat.tint,
                                                    Qt.rgba(0.48, 0.85, 0.56, batIcon.flash))
        readonly property bool showNumber: MouseBattery.low || MouseBattery.justCharged

        visible: mouseBat.reveal > 0.01
        clip: true
        width: root.vertical ? batContent.width : batContent.width * mouseBat.reveal
        height: root.vertical ? batContent.height * mouseBat.reveal : batContent.height
        opacity: mouseBat.shown * mouseBat.reveal

        Grid {
            id: batContent

            rows: root.vertical ? -1 : 1
            columns: root.vertical ? 1 : -1
            spacing: 2
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            rightPadding: root.vertical ? 0 : root.mouseGap
            bottomPadding: root.vertical ? root.mouseGap : 0

            Item {
                id: batIcon
                width: root.boxSize
                height: root.boxSize

                // Latido (≤ 20 % suave · ≤ 10 % rápido)
                property real beat: 0
                SequentialAnimation on beat {
                    running: MouseBattery.low && mouseBat.visible
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 0; to: 1
                        duration: MouseBattery.critical ? 400 : 700
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        from: 1; to: 0
                        duration: MouseBattery.critical ? 400 : 700
                        easing.type: Easing.InOutSine
                    }
                }
                readonly property real pulse: MouseBattery.low ? batIcon.beat : 0

                // Destello al quedar cargado (5 s):
                // 3 s parpadeando rápido en verde → 1 s verde fijo → 1 s apagándose
                property real flash: 0
                SequentialAnimation {
                    id: flashAnim
                    SequentialAnimation {
                        loops: 6
                        NumberAnimation {
                            target: batIcon; property: "flash"
                            from: 1; to: 0.1; duration: 250
                            easing.type: Easing.InOutSine
                        }
                        NumberAnimation {
                            target: batIcon; property: "flash"
                            from: 0.1; to: 1; duration: 250
                            easing.type: Easing.InOutSine
                        }
                    }
                    PauseAnimation { duration: 1000 }
                    NumberAnimation {
                        target: batIcon; property: "flash"
                        from: 1; to: 0; duration: 1000
                        easing.type: Easing.OutCubic
                    }
                }
                Connections {
                    target: MouseBattery
                    function onJustChargedChanged() {
                        if (MouseBattery.justCharged) flashAnim.restart();
                    }
                }

                Text {
                    id: batGlyph
                    anchors.centerIn: parent
                    text: String.fromCodePoint(root.mouseGlyph)
                    font.family: Theme.font.icons
                    font.pixelSize: Theme.size.systemIcon
                    color: MouseBattery.charging ? Theme.alpha(Theme.outline, 0.7)
                                                 : mouseBat.shownColor
                    scale: 1 + batIcon.pulse * 0.18
                    opacity: 1 - batIcon.pulse * 0.4
                }

                // Cargando: el color sube por dentro del ícono
                Item {
                    id: batFill
                    visible: MouseBattery.charging
                    anchors.left: batGlyph.left
                    anchors.right: batGlyph.right
                    anchors.bottom: batGlyph.bottom
                    height: batGlyph.height * batFill.fill
                    clip: true

                    property real fill: 0
                    NumberAnimation on fill {
                        running: MouseBattery.charging && mouseBat.visible
                        from: 0; to: 1
                        duration: 1600
                        loops: Animation.Infinite
                    }

                    Text {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: batGlyph.text
                        font: batGlyph.font
                        color: Theme.primary
                    }
                }
            }

            // Número (solo con batería baja o recién cargado)
            Text {
                visible: mouseBat.showNumber
                text: MouseBattery.level
                font.family: Theme.font.clock
                font.pixelSize: Theme.font.xs
                font.weight: Theme.font.bold
                color: mouseBat.shownColor
            }
        }
    }

    // ---------- Apagado (respaldo de Super+X) ----------
    Item {
        id: power
        width: root.boxSize
        height: root.boxSize

        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(0xF0425)
            font.family: Theme.font.icons
            font.pixelSize: Theme.size.systemIcon
            color: Theme.primary
            scale: powerMouse.pressed ? 0.88 : (powerMouse.containsMouse ? 1.1 : 1.0)

            Behavior on scale {
                NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
            }
        }

        MouseArea {
            id: powerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Power.toggle()
        }
    }

    // Logo de Tatsu (tal cual, con su círculo)
    Item {
        id: logo
        width: root.boxSize
        height: root.boxSize

        Image {
            anchors.fill: parent
            source: root.logoPath
            sourceSize.width: root.boxSize * 3
            sourceSize.height: root.boxSize * 3
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            scale: logoMouse.pressed ? 0.88 : (logoMouse.containsMouse ? 1.1 : 1.0)

            Behavior on scale {
                NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
            }
        }

        MouseArea {
            id: logoMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: SettingsPanel.toggle(logo.QsWindow.window?.screen?.name ?? "")
        }
    }
}