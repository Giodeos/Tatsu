pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Google Calendar (solo lectura)
//  · Descarga el iCal con la "dirección secreta" guardada en
//    ~/.config/ryu/gcal.url (la URL nunca pasa por el código
//    de lectura; al guardarla se pasa como argumento)
//  · Lee los eventos, incluidos los que se repiten (RRULE,
//    EXDATE y cambios de una sola ocurrencia)
//  · Se actualiza al arrancar, cada 30 minutos, al abrir el
//    calendario (si pasaron más de 5 min), al volver de
//    suspensión y reintenta a los 2 minutos si falla
//  · Si no hay dirección guardada: configured = false y el
//    calendario muestra el campo para pegarla (saveUrl)
//  · API:
//      GoogleCalendar.eventsOn(fecha) → lista de eventos del día
//        { title, location, allDay, startMs, endMs, timeText }
//      GoogleCalendar.refresh() / refreshIfStale()
//      GoogleCalendar.saveUrl(url) → true si la guardó a disco
//      GoogleCalendar.loaded / error / configured / saving
//      GoogleCalendar.saveError / eventCount / lastFetch
//  Las horas con zona distinta a la del sistema se toman como
//  hora local (suficiente para Colombia, sin horario de verano).
// ============================================================

Singleton {
    id: root

    property var byDay: ({})          // "20261206" -> [eventos]
    property bool loaded: false
    property string error: ""
    property int eventCount: 0
    property double lastFetch: 0      // ms de la última lectura buena
    property bool configured: true    // false = no hay dirección guardada
    property string saveError: ""
    readonly property bool saving: saveProc.running

    // ---------- API ----------
    function keyOf(d) {
        return d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate();
    }

    function eventsOn(date) {
        return root.byDay[root.keyOf(date)] || [];
    }

    function refreshIfStale() {
        if (Date.now() - root.lastFetch > 5 * 60 * 1000) root.refresh();
    }

    function refresh() {
        if (!fetchProc.running) fetchProc.running = true;
    }

    // Dirección secreta en formato iCal de Google Calendar
    function validUrl(u) {
        return /^https:\/\/calendar\.google\.com\/calendar\/ical\/\S+\.ics$/.test(u);
    }

    // Guarda la dirección en ~/.config/ryu/gcal.url (permisos 600).
    // La URL va como argumento ($1), nunca dentro del texto del comando.
    function saveUrl(url) {
        const u = url.trim();
        if (!root.validUrl(u)) {
            root.saveError = "No parece la dirección secreta en formato iCal (termina en .ics)";
            return false;
        }
        if (saveProc.running) return false;
        root.saveError = "";
        saveProc.command = ["sh", "-c",
            "mkdir -p \"$HOME/.config/ryu\" && umask 077 && printf '%s\\n' \"$1\" > \"$HOME/.config/ryu/gcal.url\" && chmod 600 \"$HOME/.config/ryu/gcal.url\"",
            "sh", u];
        saveProc.running = true;
        return true;
    }

    // ---------- Descarga ----------
    Process {
        id: fetchProc
        command: ["sh", "-c",
            "f=\"$HOME/.config/ryu/gcal.url\"; [ -s \"$f\" ] || exit 64; curl -fsS --max-time 30 \"$(cat \"$f\")\""]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
        onExited: code => {
            if (code === 0) {
                root.configured = true;
            } else if (code === 64) {
                root.configured = false;
                root.loaded = false;
                root.error = "";
            } else {
                root.error = "No se pudo leer el calendario (curl " + code + ")";
                retryTimer.restart();
            }
        }
    }

    Process {
        id: saveProc
        onExited: code => {
            if (code === 0) {
                root.configured = true;
                root.saveError = "";
                root.error = "";
                root.refresh();
            } else {
                root.saveError = "No se pudo guardar el archivo";
            }
        }
    }

    Timer {
        interval: 30 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    // ---------- Recuperación automática ----------
    // Reintenta a los 2 minutos si falló la descarga
    Timer {
        id: retryTimer
        interval: 2 * 60 * 1000
        onTriggered: root.refresh()
    }

    // Si el reloj da un salto (suspensión), vuelve a leer
    Timer {
        property double last: Date.now()
        interval: 60 * 1000
        running: true
        repeat: true
        onTriggered: {
            const now = Date.now();
            if (now - last > 3 * 60 * 1000) root.refresh();
            last = now;
        }
    }

    // ---------- Utilidades ----------
    function fmtTime(d) {
        const h = d.getHours();
        const h12 = h % 12 === 0 ? 12 : h % 12;
        return String(h12).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0")
               + " " + (h < 12 ? "a.m." : "p.m.");
    }

    function unescapeText(s) {
        return s.replace(/\\([nN,;\\])/g, (m, c) => (c === "n" || c === "N") ? "\n" : c);
    }

    // "20261206" | "20261206T093000" | "20261206T093000Z"
    function parseDate(value) {
        const m = value.match(/^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$/);
        if (!m) return null;
        const y = parseInt(m[1]), mo = parseInt(m[2]) - 1, d = parseInt(m[3]);
        if (m[4] === undefined) return { date: new Date(y, mo, d), allDay: true };
        const hh = parseInt(m[4]), mi = parseInt(m[5]), ss = m[6] ? parseInt(m[6]) : 0;
        if (m[7]) return { date: new Date(Date.UTC(y, mo, d, hh, mi, ss)), allDay: false };
        return { date: new Date(y, mo, d, hh, mi, ss), allDay: false };
    }

    function parseRule(value) {
        const dayIndex = { SU: 0, MO: 1, TU: 2, WE: 3, TH: 4, FR: 5, SA: 6 };
        const r = { freq: "", interval: 1, count: 0, until: null, byday: [], bymonthday: [] };
        const parts = value.split(";");
        for (let i = 0; i < parts.length; i++) {
            const eq = parts[i].indexOf("=");
            if (eq < 0) continue;
            const key = parts[i].slice(0, eq).toUpperCase();
            const val = parts[i].slice(eq + 1);
            if (key === "FREQ") r.freq = val.toUpperCase();
            else if (key === "INTERVAL") r.interval = parseInt(val) || 1;
            else if (key === "COUNT") r.count = parseInt(val) || 0;
            else if (key === "UNTIL") {
                const p = root.parseDate(val);
                if (p) r.until = p.allDay ? p.date.getTime() + 86400000 - 1 : p.date.getTime();
            } else if (key === "BYDAY") {
                const items = val.split(",");
                for (let j = 0; j < items.length; j++) {
                    const m = items[j].match(/^([+-]?\d+)?(SU|MO|TU|WE|TH|FR|SA)$/);
                    if (m) r.byday.push({ n: m[1] ? parseInt(m[1]) : 0, day: dayIndex[m[2]] });
                }
            } else if (key === "BYMONTHDAY") {
                const items = val.split(",");
                for (let j = 0; j < items.length; j++) r.bymonthday.push(parseInt(items[j]));
            }
        }
        return ["DAILY", "WEEKLY", "MONTHLY", "YEARLY"].indexOf(r.freq) >= 0 ? r : null;
    }

    // Genera las ocurrencias de un evento repetido; emit(fecha) por cada una
    function expandRule(ev, limitEnd, emit) {
        const rule = ev.rule;
        const s = ev.start.date;
        const step = Math.max(1, rule.interval);
        const hh = s.getHours(), mi = s.getMinutes(), ss = s.getSeconds();
        let count = 0;
        let stop = false;

        function push(d) {
            if (stop) return;
            const t = d.getTime();
            if (t < s.getTime()) return;
            if (t > limitEnd || (rule.until !== null && t > rule.until)) { stop = true; return; }
            count++;
            if (rule.count > 0 && count > rule.count) { stop = true; return; }
            emit(d);
        }

        if (rule.freq === "DAILY") {
            for (let k = 0; k < 20000 && !stop; k++)
                push(new Date(s.getFullYear(), s.getMonth(), s.getDate() + k * step, hh, mi, ss));

        } else if (rule.freq === "WEEKLY") {
            const days = rule.byday.length ? rule.byday.map(x => x.day) : [s.getDay()];
            const order = days.map(x => (x + 6) % 7).sort((a, b) => a - b);   // 0 = lunes
            const monday = s.getDate() - ((s.getDay() + 6) % 7);
            for (let k = 0; k < 20000 && !stop; k++) {
                for (let i = 0; i < order.length && !stop; i++)
                    push(new Date(s.getFullYear(), s.getMonth(), monday + k * 7 * step + order[i], hh, mi, ss));
            }

        } else if (rule.freq === "MONTHLY") {
            for (let k = 0; k < 5000 && !stop; k++) {
                const first = new Date(s.getFullYear(), s.getMonth() + k * step, 1);
                const y = first.getFullYear(), m = first.getMonth();
                const dim = new Date(y, m + 1, 0).getDate();
                const days = [];
                if (rule.byday.length) {
                    for (let i = 0; i < rule.byday.length; i++) {
                        const bd = rule.byday[i];
                        const firstDay = 1 + ((bd.day - first.getDay() + 7) % 7);
                        if (bd.n === 0) {
                            for (let dd = firstDay; dd <= dim; dd += 7) days.push(dd);
                        } else if (bd.n > 0) {
                            const dd = firstDay + 7 * (bd.n - 1);
                            if (dd <= dim) days.push(dd);
                        } else {
                            const lastDay = firstDay + 7 * Math.floor((dim - firstDay) / 7);
                            const dd = lastDay + 7 * (bd.n + 1);
                            if (dd >= 1) days.push(dd);
                        }
                    }
                } else {
                    const list = rule.bymonthday.length ? rule.bymonthday : [s.getDate()];
                    for (let i = 0; i < list.length; i++) {
                        const dd = list[i] > 0 ? list[i] : dim + 1 + list[i];
                        if (dd >= 1 && dd <= dim) days.push(dd);
                    }
                }
                days.sort((a, b) => a - b);
                for (let i = 0; i < days.length && !stop; i++)
                    push(new Date(y, m, days[i], hh, mi, ss));
            }

        } else if (rule.freq === "YEARLY") {
            for (let k = 0; k < 500 && !stop; k++) {
                const d = new Date(s.getFullYear() + k * step, s.getMonth(), s.getDate(), hh, mi, ss);
                if (d.getMonth() === s.getMonth()) push(d);
            }
        }
    }

    // Agrega una ocurrencia a todos los días que cubre
    function addOccurrence(map, ev, startDate, durationMs, winStart, winEnd) {
        const allDay = ev.start.allDay;
        const endMs = startDate.getTime() + durationMs;
        const endDate = new Date(endMs);
        const first = new Date(startDate.getFullYear(), startDate.getMonth(), startDate.getDate());
        const lastInstant = new Date(Math.max(endMs - 1, startDate.getTime()));
        let lastDay = new Date(lastInstant.getFullYear(), lastInstant.getMonth(), lastInstant.getDate());
        if (lastDay < first) lastDay = first;

        let timeText = "";
        if (!allDay) {
            timeText = root.fmtTime(startDate);
            if (durationMs > 0 && root.keyOf(endDate) === root.keyOf(startDate))
                timeText += " – " + root.fmtTime(endDate);
        }

        const item = {
            title: ev.title !== "" ? ev.title : "(Sin título)",
            location: ev.location,
            allDay: allDay,
            startMs: startDate.getTime(),
            endMs: endMs,
            timeText: timeText
        };

        let d = first;
        for (let n = 0; n < 366 && d <= lastDay; n++) {
            if (d >= winStart && d <= winEnd) {
                const key = root.keyOf(d);
                if (!map[key]) map[key] = [];
                map[key].push(item);
            }
            d = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1);
        }
    }

    // ---------- Lectura del iCal ----------
    function parse(text) {
        const lines = text.replace(/\r\n/g, "\n").replace(/\n[ \t]/g, "").split("\n");
        const events = [];
        let cur = null;
        let inAlarm = false;

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line === "BEGIN:VEVENT") {
                cur = { uid: "", title: "", location: "", cancelled: false,
                        start: null, end: null, rule: null, exdates: [], recId: null };
                inAlarm = false;
                continue;
            }
            if (line === "END:VEVENT") {
                if (cur && cur.start) events.push(cur);
                cur = null;
                continue;
            }
            if (!cur) continue;
            if (line === "BEGIN:VALARM") { inAlarm = true; continue; }
            if (line === "END:VALARM") { inAlarm = false; continue; }
            if (inAlarm) continue;

            const idx = line.indexOf(":");
            if (idx < 0) continue;
            const name = line.slice(0, idx).split(";")[0].toUpperCase();
            const value = line.slice(idx + 1);

            if (name === "UID") cur.uid = value;
            else if (name === "SUMMARY") cur.title = root.unescapeText(value);
            else if (name === "LOCATION") cur.location = root.unescapeText(value);
            else if (name === "STATUS") cur.cancelled = value.toUpperCase() === "CANCELLED";
            else if (name === "DTSTART") cur.start = root.parseDate(value);
            else if (name === "DTEND") cur.end = root.parseDate(value);
            else if (name === "RRULE") cur.rule = root.parseRule(value);
            else if (name === "RECURRENCE-ID") cur.recId = root.parseDate(value);
            else if (name === "EXDATE") {
                const parts = value.split(",");
                for (let j = 0; j < parts.length; j++) {
                    const p = root.parseDate(parts[j].trim());
                    if (p) cur.exdates.push(root.keyOf(p.date));
                }
            }
        }

        // Ventana: 400 días atrás, 800 días adelante
        const now = new Date();
        const winStart = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 400);
        const winEnd = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 800);
        const limitEnd = winEnd.getTime();

        // Ocurrencias cambiadas o canceladas una por una
        const overrides = {};
        for (let i = 0; i < events.length; i++) {
            if (events[i].recId) overrides[events[i].uid + ":" + root.keyOf(events[i].recId.date)] = true;
        }

        const map = {};
        for (let i = 0; i < events.length; i++) {
            const ev = events[i];
            if (ev.cancelled) continue;
            const allDay = ev.start.allDay;
            const dur = ev.end ? Math.max(0, ev.end.date.getTime() - ev.start.date.getTime())
                               : (allDay ? 86400000 : 0);

            if (ev.rule && !ev.recId) {
                root.expandRule(ev, limitEnd, d => {
                    const k = root.keyOf(d);
                    if (ev.exdates.indexOf(k) >= 0) return;
                    if (overrides[ev.uid + ":" + k]) return;
                    root.addOccurrence(map, ev, d, dur, winStart, winEnd);
                });
            } else {
                root.addOccurrence(map, ev, ev.start.date, dur, winStart, winEnd);
            }
        }

        // Orden: todo el día primero, luego por hora
        for (const key in map) {
            map[key].sort((a, b) => a.allDay === b.allDay ? a.startMs - b.startMs : (a.allDay ? -1 : 1));
        }

        root.byDay = map;
        root.eventCount = events.length;
        root.error = "";
        root.loaded = true;
        root.lastFetch = Date.now();
        console.log("GoogleCalendar:", events.length, "eventos leidos,",
                    Object.keys(map).length, "dias con eventos");
    }
}
