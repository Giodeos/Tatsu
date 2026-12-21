import QtQuick
import Quickshell
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Contenido del calendario
//  Dos columnas (proporción cercana a 16:9):
//  · Izquierda: calendario y agenda
//    - Encabezado "Martes, 01 de diciembre": solo con la barra
//      vertical (en horizontal la fecha larga va en el reloj)
//    - Título "Diciembre 2026 ▾": clic → meses → años
//    - Flechas y rueda (solo sobre los días): mes, año o
//      bloque de 12 años
//    - Botón Hoy y botón de Google Calendar (ventana app)
//    - Semana desde el lunes y número de semana (ISO)
//    - Hoy resaltado; festivos y domingos en color de error
//    - Google Calendar: punto en los días con eventos; clic en
//      un día → su agenda debajo
//    - Agenda: 3 filas fijas; si hay más, se desplaza con la
//      rueda sobre la agenda
//    - Si no hay dirección iCal guardada (o al pulsar el
//      engranaje del pie) la agenda se cambia por un campo
//      para pegarla y guardarla (GoogleCalendar.saveUrl)
//  · Derecha: clima (WeatherCard), eventos astronómicos
//    (AstroEvents; 4 filas, rueda, textos largos se deslizan)
//    y próximos 3 festivos
//  zoom: tamaño de todo el panel (1.0 = original, 1.10 = +10 %)
//  open: al pasar a true vuelve siempre al mes actual.
//  wantsKeyboard: true cuando se muestra el campo de texto
//  (quien aloja el panel debe pedirle el teclado a la capa).
// ============================================================

Item {
    id: root

    property bool open: false
    onOpenChanged: {
        if (root.open) {
            root.goToday();
            GoogleCalendar.refreshIfStale();
            AstroEvents.refreshIfStale();
            agendaList.positionViewAtBeginning();
            astroList.positionViewAtBeginning();
        } else {
            root.editing = false;
            urlField.text = "";
        }
    }

    // ---------- Configuración de la dirección iCal ----------
    property bool editing: false
    readonly property bool showSetup: !GoogleCalendar.configured || root.editing
    readonly property bool wantsKeyboard: root.showSetup
    onEditingChanged: if (root.editing) Qt.callLater(() => urlField.forceActiveFocus())

    function submitUrl() {
        if (GoogleCalendar.saveUrl(urlField.text)) {
            urlField.text = "";
            root.editing = false;
        }
    }

    // ---------- Tamaño general ----------
    readonly property real zoom: 1.10

    // ---------- Medidas (sin zoom) ----------
    readonly property int cell: 40
    readonly property int cellGap: 2
    readonly property int columns: 8          // Sem + 7 días
    readonly property int headRow: 26
    readonly property int contentWidth: root.columns * root.cell + (root.columns - 1) * root.cellGap
    readonly property int viewsHeight: root.headRow + 6 * root.cell + 6 * root.cellGap
    readonly property int sideWidth: 420      // columna derecha (clima, astronomía, festivos)
    readonly property int whenWidth: 84       // columna "Mañana / en N días"
    readonly property int colGap: 16          // espacio a cada lado del separador
    readonly property int rowHeight: 26
    readonly property int agendaRows: 3       // filas visibles de la agenda (el resto con rueda)
    readonly property int astroRows: 4        // filas visibles de eventos astronómicos
    readonly property int footHeight: 22

    // Tamaños de letra del calendario (más grandes que la barra)
    readonly property int titleSize: Theme.font.lg       // 20 · encabezado
    readonly property int monthSize: Theme.font.md + 2   // 17 · mes y año
    readonly property int daySize: Theme.font.md         // 15 · días
    readonly property int headSize: Theme.font.sm        // 13 · L M M J V S D
    readonly property int weekSize: Theme.font.xs + 1    // 12 · número de semana
    readonly property int listSize: Theme.font.md        // 15 · listas
    readonly property int smallSize: Theme.font.sm       // 13 · "en 7 días"

    // Tamaño del contenido sin zoom y tamaño final del panel
    readonly property real baseWidth: root.contentWidth + root.colGap * 2 + 1 + root.sideWidth
    readonly property real baseHeight: Math.max(col.implicitHeight, side.implicitHeight)

    implicitWidth: root.baseWidth * root.zoom
    implicitHeight: root.baseHeight * root.zoom
    width: implicitWidth
    height: implicitHeight

    // ---------- Textos ----------
    readonly property var daysLong: ["Domingo", "Lunes", "Martes", "Miércoles", "Jueves", "Viernes", "Sábado"]
    readonly property var monthsLong: ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
    readonly property var monthsTitle: ["Enero", "Febrero", "Marzo", "Abril", "Mayo", "Junio", "Julio", "Agosto", "Septiembre", "Octubre", "Noviembre", "Diciembre"]
    readonly property var monthsShort: ["Ene", "Feb", "Mar", "Abr", "May", "Jun", "Jul", "Ago", "Sep", "Oct", "Nov", "Dic"]
    readonly property var headers: ["Sem", "L", "M", "M", "J", "V", "S", "D"]

    // ---------- Hoy (cambia solo al cambiar de día) ----------
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property int todayKey: Festivos.keyOf(clock.date)
    readonly property var today: new Date(Math.floor(root.todayKey / 10000),
                                          Math.floor(root.todayKey / 100) % 100 - 1,
                                          root.todayKey % 100)
    readonly property int todayYear: root.today.getFullYear()
    readonly property int todayMonth: root.today.getMonth()
    readonly property string todayHoliday: Festivos.nameOf(root.today)
    readonly property string dateTitle: root.daysLong[root.today.getDay()] + ", "
    + String(root.today.getDate()).padStart(2, "0")
    + " de " + root.monthsLong[root.todayMonth]

    // ---------- Vista: días · meses · años ----------
    property string mode: "days"
    property int viewYear: root.todayYear
    property int viewMonth: root.todayMonth
    readonly property bool onCurrentMonth: root.mode === "days"
    && root.viewYear === root.todayYear
    && root.viewMonth === root.todayMonth
    readonly property int yearsStart: Math.floor(root.viewYear / 12) * 12

    readonly property string navTitle: root.mode === "days" ? root.monthsTitle[root.viewMonth] + " " + root.viewYear
    : root.mode === "months" ? String(root.viewYear)
    : root.yearsStart + " – " + (root.yearsStart + 11)

    // ---------- Día elegido para la agenda (null = hoy) ----------
    property var selDate: null
    readonly property var agendaDate: root.selDate !== null ? root.selDate : root.today
    readonly property int agendaKey: Festivos.keyOf(root.agendaDate)
    readonly property string agendaTitle: root.agendaKey === root.todayKey
    ? "Hoy"
    : root.daysLong[root.agendaDate.getDay()] + " " + root.agendaDate.getDate()
    + " de " + root.monthsLong[root.agendaDate.getMonth()]
    readonly property string sideTitle: !root.showSetup ? "Agenda · " + root.agendaTitle
    : GoogleCalendar.configured ? "Cambiar dirección iCal"
    : "Conectar Google Calendar"
    readonly property var agendaEvents: GoogleCalendar.eventsOn(root.agendaDate)

    function selectDay(d) {
        root.selDate = d;
        if (d.getMonth() !== root.viewMonth || d.getFullYear() !== root.viewYear) {
            root.viewYear = d.getFullYear();
            root.viewMonth = d.getMonth();
        }
    }

    function goToday() {
        root.viewYear = root.todayYear;
        root.viewMonth = root.todayMonth;
        root.mode = "days";
        root.selDate = null;
    }

    function shiftMonth(n) {
        const d = new Date(root.viewYear, root.viewMonth + n, 1);
        root.viewYear = d.getFullYear();
        root.viewMonth = d.getMonth();
    }

    // Flechas y rueda: según la vista
    function step(n) {
        if (root.mode === "days") root.shiftMonth(n);
        else if (root.mode === "months") root.viewYear += n;
        else root.viewYear += 12 * n;
    }

    // Clic en el título: días → meses → años → días
    function zoomOut() {
        root.mode = root.mode === "days" ? "months"
        : root.mode === "months" ? "years"
        : "days";
    }

    // 6 semanas fijas (el panel no cambia de alto entre meses)
    readonly property var cells: {
        const first = new Date(root.viewYear, root.viewMonth, 1);
        const offset = (first.getDay() + 6) % 7;       // lunes = 0
        const out = [];
        for (let r = 0; r < 6; r++) {
            const monday = new Date(root.viewYear, root.viewMonth, 1 - offset + r * 7);
            out.push({ week: true, label: String(Festivos.weekNumber(monday)),
                inMonth: true, today: false, holiday: "", sunday: false,
                date: null, key: 0, events: 0 });
            for (let c = 0; c < 7; c++) {
                const d = new Date(monday.getFullYear(), monday.getMonth(), monday.getDate() + c);
                out.push({ week: false, label: String(d.getDate()),
                    inMonth: d.getMonth() === root.viewMonth,
                         today: Festivos.keyOf(d) === root.todayKey,
                         holiday: Festivos.nameOf(d),
                         sunday: c === 6,
                         date: d,
                         key: Festivos.keyOf(d),
                         events: GoogleCalendar.eventsOn(d).length });
            }
        }
        return out;
    }

    // ---------- Próximos festivos y eventos astronómicos ----------
    readonly property var nextHolidays: Festivos.upcoming(root.today, 3)
    readonly property var nextAstro: AstroEvents.upcoming(root.today, 12, 31)

    function whenText(date) {
        const n = Festivos.daysBetween(root.today, date);
        if (n === 0) return "Hoy";
        if (n === 1) return "Mañana";
        return "en " + n + " días";
    }

    // ---------- Rueda del mouse (solo sobre los días) ----------
    MouseArea {
        anchors.left: parent.left
        anchors.top: parent.top
        width: root.contentWidth * root.zoom
        height: (views.y + views.height) * root.zoom
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            if (wheel.angleDelta.y > 0) root.step(-1);
            else if (wheel.angleDelta.y < 0) root.step(1);
        }
    }

    // ---------- Botón de flecha ----------
    component NavButton: Item {
        id: btn
        property int glyph: 0
        signal clicked()

        width: 34
        height: 34

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.full
            color: btnArea.containsMouse ? Theme.alpha(Theme.primary, Theme.state.focus) : "transparent"
            Behavior on color {
                ColorAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
            }
        }

        Text {
            anchors.centerIn: parent
            text: String.fromCodePoint(btn.glyph)
            font.family: Theme.font.icons
            font.pixelSize: 24
            color: Theme.primary
            scale: btnArea.pressed ? 0.88 : 1.0
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    // ---------- Casilla de mes o año ----------
    component PickCell: Item {
        id: pick
        property string label: ""
        property bool current: false     // mes/año de hoy
        property bool selected: false    // el que se está viendo
        signal picked()

        width: Math.floor((root.contentWidth - 2 * Theme.spacing.sm) / 3)
        height: Math.floor((root.viewsHeight - 3 * Theme.spacing.sm) / 4)

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius.lg
            color: pick.current ? Theme.primary
            : pickArea.containsMouse ? Theme.alpha(Theme.primary, Theme.state.focus)
            : pick.selected ? Theme.alpha(Theme.primary, Theme.state.hover)
            : "transparent"
            border.width: pick.selected && !pick.current ? 1 : 0
            border.color: Theme.alpha(Theme.primary, 0.6)
            Behavior on color {
                ColorAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
            }
        }

        RyuText {
            anchors.centerIn: parent
            text: pick.label
            size: root.daySize
            weight: pick.current ? Theme.font.bold : Theme.font.medium
            color: pick.current ? Theme.primaryText : Theme.surfaceText
        }

        MouseArea {
            id: pickArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pick.picked()
        }
    }

    // ============================================================
    //  Todo el contenido va dentro de "scaler": se dibuja a
    //  tamaño normal y se agranda con root.zoom.
    // ============================================================
    Item {
        id: scaler
        width: root.baseWidth
        height: root.baseHeight
        scale: root.zoom
        transformOrigin: Item.TopLeft

        // ========================================================
        //  Columna izquierda: calendario y agenda
        // ========================================================
        Column {
            id: col
            width: root.contentWidth
            spacing: Theme.spacing.md

            // ---------- Encabezado (solo barra vertical) ----------
            Column {
                visible: Theme.barVertical
                width: parent.width
                spacing: 2

                RyuText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: root.dateTitle
                    size: root.titleSize
                    weight: Theme.font.regular
                    color: Theme.surfaceText
                }
            }

            // Festivo de hoy (siempre visible si hoy es festivo)
            RyuText {
                visible: root.todayHoliday !== ""
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: "Hoy es festivo · " + root.todayHoliday
                size: root.smallSize
                weight: Theme.font.medium
                color: Theme.error
            }

            // ---------- Navegación ----------
            Item {
                width: parent.width
                height: 34

                // Título: clic → meses → años
                Item {
                    id: titleBtn
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: titleRow.width + Theme.spacing.md * 2
                    height: 34

                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.radius.full
                        color: titleArea.containsMouse ? Theme.alpha(Theme.primary, Theme.state.focus) : "transparent"
                        Behavior on color {
                            ColorAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
                        }
                    }

                    Row {
                        id: titleRow
                        anchors.centerIn: parent
                        spacing: Theme.spacing.xs

                        RyuText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.navTitle
                            size: root.monthSize
                            weight: Theme.font.bold
                            color: Theme.primary
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: String.fromCodePoint(0xF0140)
                            font.family: Theme.font.icons
                            font.pixelSize: 20
                            color: Theme.primary
                            rotation: root.mode === "days" ? 0 : 180
                            Behavior on rotation {
                                NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
                            }
                        }
                    }

                    MouseArea {
                        id: titleArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.zoomOut()
                    }
                }

                // Hoy · ‹ · › · Google Calendar
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Item {
                        id: todayBtn
                        anchors.verticalCenter: parent.verticalCenter
                        width: todayText.implicitWidth + Theme.spacing.md * 2
                        height: 28
                        opacity: root.onCurrentMonth && root.selDate === null ? 0 : 1
                        visible: opacity > 0
                        Behavior on opacity {
                            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radius.full
                            color: todayArea.containsMouse ? Theme.alpha(Theme.primary, Theme.state.focus * 1.5)
                            : Theme.alpha(Theme.primary, Theme.state.hover)
                            border.width: 1
                            border.color: Theme.alpha(Theme.primary, 0.6)
                        }

                        RyuText {
                            id: todayText
                            anchors.centerIn: parent
                            text: "Hoy"
                            size: root.smallSize
                            weight: Theme.font.bold
                            color: Theme.primary
                        }

                        MouseArea {
                            id: todayArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.goToday()
                        }
                    }

                    NavButton {
                        glyph: 0xF0141
                        onClicked: root.step(-1)
                    }

                    NavButton {
                        glyph: 0xF0142
                        onClicked: root.step(1)
                    }

                    NavButton {
                        glyph: 0xF00ED
                        onClicked: Quickshell.execDetached(["chromium", "--app=https://calendar.google.com/calendar/u/0/r"])
                    }
                }
            }

            // ---------- Vistas (mismo tamaño: el panel no salta) ----------
            Item {
                id: views
                width: root.contentWidth
                height: root.viewsHeight

                // ----- Días -----
                Grid {
                    columns: root.columns
                    spacing: root.cellGap
                    opacity: root.mode === "days" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
                    }

                    // Encabezados: Sem L M M J V S D
                    Repeater {
                        model: root.headers

                        RyuText {
                            required property var modelData
                            required property int index

                            width: root.cell
                            height: root.headRow
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: modelData
                            size: index === 0 ? root.weekSize : root.headSize
                            weight: Theme.font.bold
                            color: index === 0 ? Theme.alpha(Theme.outline, 0.8)
                            : index === 7 ? Theme.error
                            : Theme.surfaceVariantText
                        }
                    }

                    // Semanas y días
                    Repeater {
                        model: root.cells

                        Item {
                            id: dayCell
                            required property var modelData

                            readonly property bool isWeek: modelData.week
                            readonly property bool isToday: modelData.today
                            readonly property bool isHoliday: modelData.holiday !== ""
                            readonly property bool inMonth: modelData.inMonth
                            readonly property bool hasEvents: !isWeek && modelData.events > 0
                            readonly property bool isSel: !isWeek && modelData.key === root.agendaKey

                            width: root.cell
                            height: root.cell

                            Rectangle {
                                anchors.centerIn: parent
                                width: root.cell - 4
                                height: root.cell - 4
                                radius: 10
                                color: dayCell.isWeek ? "transparent"
                                : dayCell.isToday ? Theme.primary
                                : (dayCell.isHoliday && dayCell.inMonth) ? Theme.alpha(Theme.error, 0.16)
                                : dayArea.containsMouse ? Theme.alpha(Theme.primary, Theme.state.focus)
                                : "transparent"
                                border.width: dayCell.isSel && !dayCell.isToday ? 1.5 : 0
                                border.color: Theme.primary
                            }

                            // Número
                            Text {
                                anchors.centerIn: parent
                                text: dayCell.modelData.label
                                font.family: dayCell.isWeek ? Theme.font.ui : Theme.font.clock
                                font.pixelSize: dayCell.isWeek ? root.weekSize : root.daySize
                                font.weight: dayCell.isToday ? Theme.font.bold : Theme.font.medium
                                font.features: { "tnum": 1 }
                                color: dayCell.isWeek ? Theme.alpha(Theme.outline, 0.8)
                                : dayCell.isToday ? Theme.primaryText
                                : (dayCell.isHoliday || dayCell.modelData.sunday) ? Theme.error
                                : Theme.surfaceText
                                opacity: dayCell.isWeek || dayCell.inMonth ? 1 : 0.35
                            }

                            // Punto de Google Calendar: arriba a la derecha
                            Rectangle {
                                visible: dayCell.hasEvents
                                width: 5
                                height: 5
                                radius: 3
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.top: parent.top
                                anchors.topMargin: 7
                                color: dayCell.isToday ? Theme.primaryText : Theme.primary
                                opacity: dayCell.inMonth ? 1 : 0.35
                            }

                            // Clic: elige el día para la agenda
                            MouseArea {
                                id: dayArea
                                anchors.fill: parent
                                enabled: !dayCell.isWeek
                                hoverEnabled: true
                                cursorShape: dayCell.isWeek ? Qt.ArrowCursor : Qt.PointingHandCursor
                                onClicked: root.selectDay(dayCell.modelData.date)
                            }
                        }
                    }
                }

                // ----- Meses -----
                Grid {
                    columns: 3
                    spacing: Theme.spacing.sm
                    opacity: root.mode === "months" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
                    }

                    Repeater {
                        model: 12

                        PickCell {
                            required property int index
                            label: root.monthsTitle[index]
                            current: root.viewYear === root.todayYear && index === root.todayMonth
                            selected: index === root.viewMonth
                            onPicked: {
                                root.viewMonth = index;
                                root.mode = "days";
                            }
                        }
                    }
                }

                // ----- Años -----
                Grid {
                    columns: 3
                    spacing: Theme.spacing.sm
                    opacity: root.mode === "years" ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity {
                        NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
                    }

                    Repeater {
                        model: 12

                        PickCell {
                            required property int index
                            readonly property int year: root.yearsStart + index
                            label: String(year)
                            current: year === root.todayYear
                            selected: year === root.viewYear
                            onPicked: {
                                root.viewYear = year;
                                root.mode = "months";
                            }
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.alpha(Theme.primary, 0.35) }

            // ---------- Título: agenda o configuración ----------
            RyuText { width: parent.width; elide: Text.ElideRight; size: root.smallSize + 1; weight: Theme.font.bold; color: Theme.surfaceVariantText
                text: root.sideTitle
            }

            // Alto fijo: el panel no salta al cambiar de día
            Item {
                width: parent.width
                height: root.showSetup ? 104 : root.agendaRows * root.rowHeight

                // ----- Agenda (Google Calendar) -----
                Item {
                    anchors.fill: parent
                    visible: !root.showSetup

                    RyuText {
                        visible: root.agendaEvents.length === 0
                        width: parent.width
                        height: root.rowHeight
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: !GoogleCalendar.loaded
                        ? (GoogleCalendar.error !== "" ? GoogleCalendar.error : "Cargando…")
                        : "Sin eventos"
                        size: root.listSize
                        color: Theme.surfaceVariantText
                    }

                    // Lista con rueda si hay más de 3 eventos
                    ListView {
                        id: agendaList
                        anchors.fill: parent
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.agendaEvents

                        delegate: Item {
                            id: aRow
                            required property var modelData

                            width: agendaList.width
                            height: root.rowHeight

                            Text {
                                id: aTime
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 86
                                text: aRow.modelData.allDay ? "Todo el día"
                                : aRow.modelData.timeText.split(" – ")[0]
                                font.family: Theme.font.clock
                                font.pixelSize: root.smallSize
                                font.weight: Theme.font.medium
                                font.features: { "tnum": 1 }
                                color: Theme.primary
                            }

                            RyuText {
                                anchors.left: aTime.right
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                elide: Text.ElideRight
                                text: aRow.modelData.title
                                size: root.listSize
                                color: Theme.surfaceText
                            }
                        }
                    }

                    // Aviso discreto de que hay más abajo
                    Text {
                        visible: agendaList.contentHeight > agendaList.height + 1 && !agendaList.atYEnd
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        text: String.fromCodePoint(0xF0140)
                        font.family: Theme.font.icons
                        font.pixelSize: 16
                        color: Theme.primary
                    }
                }

                // ----- Campo para pegar la dirección iCal -----
                Item {
                    anchors.fill: parent
                    visible: root.showSetup

                    RyuText {
                        x: 0
                        y: 0
                        width: parent.width
                        height: 46
                        wrapMode: Text.WordWrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        text: "Pega la «Dirección secreta en formato iCal» (Integrar el calendario)."
                        size: root.smallSize - 1
                        color: Theme.surfaceVariantText
                    }

                    Rectangle {
                        id: urlBox
                        x: 0
                        y: 50
                        width: parent.width - 84
                        height: 32
                        radius: 8
                        color: Theme.alpha(Theme.primary, Theme.state.hover)
                        border.width: urlField.activeFocus ? 1.5 : 1
                        border.color: urlField.activeFocus ? Theme.primary : Theme.alpha(Theme.primary, 0.4)

                        TextInput {
                            id: urlField
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: TextInput.AlignVCenter
                            clip: true
                            selectByMouse: true
                            font.family: Theme.font.ui
                            font.pixelSize: root.smallSize
                            color: Theme.surfaceText
                            selectionColor: Theme.primary
                            selectedTextColor: Theme.primaryText
                            onAccepted: root.submitUrl()
                            Keys.onEscapePressed: {
                                urlField.text = "";
                                root.editing = false;
                            }
                        }

                        RyuText {
                            visible: urlField.text === ""
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Pega la dirección aquí…"
                            width: parent.width - 20
                            elide: Text.ElideRight
                            size: root.smallSize
                            color: Theme.surfaceVariantText
                            opacity: 0.7
                        }
                    }

                    Rectangle {
                        x: urlBox.width + 6
                        y: 50
                        width: parent.width - urlBox.width - 6
                        height: 32
                        radius: 8
                        color: saveArea.containsMouse && !GoogleCalendar.saving
                        ? Qt.lighter(Theme.primary, 1.15) : Theme.primary
                        opacity: GoogleCalendar.saving ? 0.6 : 1

                        RyuText {
                            anchors.centerIn: parent
                            text: GoogleCalendar.saving ? "Guardando…" : "Guardar"
                            size: root.smallSize
                            weight: Theme.font.bold
                            color: Theme.primaryText
                        }

                        MouseArea {
                            id: saveArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.submitUrl()
                        }
                    }

                    RyuText {
                        x: 0
                        y: 86
                        width: parent.width
                        height: 16
                        elide: Text.ElideRight
                        text: GoogleCalendar.saveError
                        size: root.smallSize - 1
                        color: Theme.error
                    }
                }
            }

            // Hueco para el pie (el pie se dibuja abajo del todo)
            Item {
                width: 1
                height: root.footHeight
            }
        }

        // ---------- Pie izquierdo: última actualización + engranaje ----------
        Item {
            x: 0
            y: root.baseHeight - height
            width: root.contentWidth
            height: root.footHeight

            RyuText {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 28
                elide: Text.ElideRight
                visible: GoogleCalendar.configured
                text: GoogleCalendar.loaded
                ? "Google Calendar · actualizado " + GoogleCalendar.fmtTime(new Date(GoogleCalendar.lastFetch))
                + (GoogleCalendar.error !== "" ? " · sin actualizar" : "")
                : (GoogleCalendar.error !== "" ? GoogleCalendar.error : "Google Calendar · cargando…")
                size: root.smallSize - 1
                color: GoogleCalendar.error !== "" ? Theme.error : Theme.surfaceVariantText
            }

            // Engranaje: cambiar la dirección iCal
            Item {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                visible: GoogleCalendar.configured

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.radius.full
                    color: gearArea.containsMouse || root.editing
                    ? Theme.alpha(Theme.primary, Theme.state.focus) : "transparent"
                }

                Text {
                    anchors.centerIn: parent
                    text: String.fromCodePoint(0xF0493)
                    font.family: Theme.font.icons
                    font.pixelSize: 16
                    color: Theme.primary
                }

                MouseArea {
                    id: gearArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.editing = !root.editing
                }
            }
        }

        // ---------- Separador vertical entre columnas ----------
        Rectangle {
            x: root.contentWidth + root.colGap
            y: 0
            width: 1
            height: root.baseHeight
            color: Theme.alpha(Theme.primary, 0.35)
        }

        // ========================================================
        //  Columna derecha: clima, eventos astronómicos y festivos
        // ========================================================
        Column {
            id: side
            x: root.contentWidth + root.colGap * 2 + 1
            y: 0
            width: root.sideWidth
            spacing: Theme.spacing.md

            // ---------- Clima ----------
            WeatherCard {
                width: parent.width
                smallSize: root.smallSize
                listSize: root.listSize
            }

            // ---------- Eventos Astronómicos ----------
            RyuText { width: parent.width; elide: Text.ElideRight; size: root.smallSize + 1; weight: Theme.font.bold; color: Theme.surfaceVariantText
                text: "Eventos Astronómicos"
            }

            Item {
                width: parent.width
                height: root.astroRows * root.rowHeight + (root.astroRows - 1) * Theme.spacing.xs

                RyuText {
                    visible: astroList.count === 0
                    width: parent.width
                    height: root.rowHeight
                    verticalAlignment: Text.AlignVCenter
                    text: AstroEvents.loaded ? "Sin eventos en los próximos 31 días"
                    : (AstroEvents.error !== "" ? AstroEvents.error : "Cargando…")
                    size: root.smallSize
                    color: AstroEvents.error !== "" && !AstroEvents.loaded ? Theme.error : Theme.surfaceVariantText
                }

                ListView {
                    id: astroList
                    anchors.fill: parent
                    clip: true
                    spacing: Theme.spacing.xs
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.nextAstro

                    delegate: Item {
                        id: asRow
                        required property var modelData
                        readonly property var when: new Date(modelData.ms)

                        width: astroList.width
                        height: root.rowHeight

                        Text {
                            id: asDate
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 58
                            text: asRow.when.getDate() + " " + root.monthsShort[asRow.when.getMonth()]
                            font.family: Theme.font.clock
                            font.pixelSize: root.listSize
                            font.weight: Theme.font.medium
                            font.features: { "tnum": 1 }
                            color: Theme.primary
                        }

                        Marquee {
                            active: root.open
                            anchors.left: asDate.right
                            anchors.right: asWhen.left
                            anchors.rightMargin: Theme.spacing.sm
                            anchors.verticalCenter: parent.verticalCenter
                            text: asRow.modelData.name
                            fontFamily: Theme.font.ui
                            fontSize: root.listSize
                            color: Theme.surfaceText
                        }

                        RyuText {
                            id: asWhen; width: root.whenWidth; horizontalAlignment: Text.AlignRight; font.features: { "tnum": 1 }
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.whenText(asRow.when)
                            size: root.smallSize
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: Theme.alpha(Theme.primary, 0.35) }

            // ---------- Próximos festivos ----------
            RyuText { width: parent.width; elide: Text.ElideRight; size: root.smallSize + 1; weight: Theme.font.bold; color: Theme.surfaceVariantText
                text: "Próximos festivos"
            }

            Column {
                width: parent.width
                spacing: Theme.spacing.xs

                Repeater {
                    model: root.nextHolidays

                    Item {
                        id: hRow
                        required property var modelData

                        width: parent.width
                        height: root.rowHeight

                        Text {
                            id: hDate
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: 58
                            text: hRow.modelData.date.getDate() + " " + root.monthsShort[hRow.modelData.date.getMonth()]
                            font.family: Theme.font.clock
                            font.pixelSize: root.listSize
                            font.weight: Theme.font.medium
                            font.features: { "tnum": 1 }
                            color: Theme.primary
                        }

                        RyuText {
                            anchors.left: hDate.right
                            anchors.right: hWhen.left
                            anchors.rightMargin: Theme.spacing.sm
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            text: hRow.modelData.name
                            size: root.listSize
                            color: Theme.surfaceText
                        }

                        RyuText {
                            id: hWhen; width: root.whenWidth; horizontalAlignment: Text.AlignRight; font.features: { "tnum": 1 }
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.whenText(hRow.modelData.date)
                            size: root.smallSize
                            color: Theme.surfaceVariantText
                        }
                    }
                }
            }
        }
    }
}
