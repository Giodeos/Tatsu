pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Eventos astronómicos
//  · USNO (aa.usno.navy.mil, sin clave): fases de la Luna,
//    equinoccios, solsticios, perihelio, afelio y eclipses
//    solares del año actual y el siguiente
//  · In-The-Sky.org (RSS para la latitud de Cúcuta):
//    conjunciones, oposiciones, retrogradaciones, eclipses
//    lunares y lluvias de meteoros principales. Solo trae la
//    semana cercana; se acumula en la copia en disco
//  · Copia en ~/.cache/ryu/astro.json: funciona sin internet
//  · Se actualiza al arrancar, cada 6 horas, al abrir el panel
//    (si pasó más de 1 hora) y reintenta a los 5 min si falla
//  · API:
//      AstroEvents.upcoming(fecha, n, días) → próximos eventos
//        { key, ms, name, kind }   kind: moon | season |
//        eclipse | meteor | planet | other
//      AstroEvents.events / loaded / error / lastFetch
//      AstroEvents.refresh() / refreshIfStale()
// ============================================================

Singleton {
    id: root

    readonly property real latitude: 7.9
    readonly property real longitude: -72.5
    readonly property string timezone: "America/Bogota"
    readonly property string cachePath: Quickshell.env("HOME") + "/.cache/ryu/astro.json"

    property var usno: []          // eventos de USNO
    property var sky: ({})         // eventos de In-The-Sky acumulados (clave → evento)
    property var events: []        // todos, ordenados por fecha
    property bool loaded: false
    property string error: ""
    property double lastFetch: 0

    // ---------- Consultas ----------
    function upcoming(from, n, days) {
        const d0 = new Date(from ? from : new Date());
        d0.setHours(0, 0, 0, 0);
        const start = d0.getTime();
        const end = start + (days || 31) * 86400000;
        const out = [];
        for (const e of events) {
            if (e.ms >= start && e.ms < end) {
                out.push(e);
                if (out.length >= n) break;
            }
        }
        return out;
    }

    function refresh() {
        if (!fetchProc.running) fetchProc.running = true;
    }

    function refreshIfStale() {
        if (Date.now() - lastFetch > 60 * 60 * 1000) refresh();
    }

    // ---------- Utilidades ----------
    function dayKey(d) {
        return d.getFullYear() * 10000 + (d.getMonth() + 1) * 100 + d.getDate();
    }

    function make(date, name, kind) {
        return { key: dayKey(date), ms: date.getTime(), name: name, kind: kind };
    }

    function rebuild() {
        const all = usno.slice();
        for (const k in sky) all.push(sky[k]);
        all.sort((a, b) => a.ms - b.ms);
        const seen = {};
        const out = [];
        for (const e of all) {
            const id = e.key + "|" + e.name;
            if (seen[id]) continue;
            seen[id] = true;
            out.push(e);
        }
        events = out;
    }

    function decode(s) {
        return s.replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
        .replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/&#176;/g, "°");
    }

    // ---------- Traducciones ----------
    readonly property var months: ({ Jan: 1, Feb: 2, Mar: 3, Apr: 4, May: 5, Jun: 6,
        Jul: 7, Aug: 8, Sep: 9, Oct: 10, Nov: 11, Dec: 12 })

    readonly property var bodies: ({ Moon: "la Luna", Mercury: "Mercurio", Venus: "Venus",
        Mars: "Marte", Jupiter: "Júpiter", Saturn: "Saturno",
        Uranus: "Urano", Neptune: "Neptuno", Pluto: "Plutón" })

    // Solo las lluvias de meteoros principales (el orden importa)
    readonly property var meteors: [
        ["δ-Aquariid", "Delta Acuáridas"],
        ["Quadrantid", "Cuadrántidas"],
        ["Lyrid", "Líridas"],
        ["Aquariid", "Eta Acuáridas"],
        ["Perseid", "Perseidas"],
        ["Draconid", "Dracónidas"],
        ["Orionid", "Oriónidas"],
        ["Leonid", "Leónidas"],
        ["Geminid", "Gemínidas"],
        ["Ursid", "Úrsidas"]
    ]

    function body(x) { return bodies[x] || x; }
    function cap(s) { return s.charAt(0).toUpperCase() + s.slice(1); }

    function phaseName(p) {
        switch (p) {
            case "New Moon": return "Luna nueva";
            case "First Quarter": return "Cuarto creciente";
            case "Full Moon": return "Luna llena";
            case "Last Quarter": return "Cuarto menguante";
            default: return null;
        }
    }

    function seasonName(p, month) {
        if (p === "Equinox") return month < 6 ? "Equinoccio de marzo" : "Equinoccio de septiembre";
        if (p === "Solstice") return month < 9 ? "Solsticio de junio" : "Solsticio de diciembre";
        if (p === "Perihelion") return "Perihelio de la Tierra";
        if (p === "Aphelion") return "Afelio de la Tierra";
        return null;
    }

    function eclipseName(ev) {
        const m = String(ev).match(/^(Total|Annular|Partial|Hybrid) Solar Eclipse/i);
        if (!m) return "Eclipse solar";
        return "Eclipse solar " + ({ total: "total", annular: "anular", partial: "parcial",
            hybrid: "híbrido" })[m[1].toLowerCase()];
    }

    // Título de In-The-Sky → { name, kind } o null si se descarta
    function translate(t) {
        let m;
        // Lo que ya trae USNO, o duplicados
        if (/New Moon|Full Moon|First Quarter|Last Quarter/i.test(t)) return null;
        if (/equinox|solstice|solar eclipse|Close approach|^The Moon at /i.test(t)) return null;

        if ((m = t.match(/^(.+?) meteor shower/i))) {
            for (const pair of meteors)
                if (m[1].indexOf(pair[0]) !== -1)
                    return { name: "Lluvia de meteoros " + pair[1], kind: "meteor" };
            return null;                       // lluvia menor: se descarta
        }
        if ((m = t.match(/(total|partial|penumbral) lunar eclipse/i)))
            return { name: "Eclipse lunar " + ({ total: "total", partial: "parcial",
                penumbral: "penumbral" })[m[1].toLowerCase()],
                kind: "eclipse" };
                if ((m = t.match(/^Conjunction of (?:the )?(\w+) and (?:the )?(\w+)/)))
                    return { name: "Conjunción de " + body(m[1]) + " y " + body(m[2]), kind: "planet" };
        if ((m = t.match(/^(\w+) at opposition/)))
            return { name: cap(body(m[1])) + " en oposición", kind: "planet" };
        if ((m = t.match(/^(\w+) ends retrograde motion/)))
            return { name: cap(body(m[1])) + " termina su movimiento retrógrado", kind: "planet" };
        if ((m = t.match(/^(\w+) (?:enters|begins) retrograde motion/)))
            return { name: cap(body(m[1])) + " inicia su movimiento retrógrado", kind: "planet" };
        if ((m = t.match(/^(\w+) at greatest elongation (east|west)/i)))
            return { name: cap(body(m[1])) + " en máxima elongación "
                + (m[2].toLowerCase() === "east" ? "este" : "oeste"), kind: "planet" };
                if ((m = t.match(/^(\w+) at (superior|inferior) (?:solar )?conjunction/i)))
                    return { name: cap(body(m[1])) + " en conjunción " + m[2].toLowerCase(), kind: "planet" };

        return { name: t, kind: "other" };     // sin traducción: queda en inglés
    }

    // ---------- Descarga (USNO año actual y siguiente + RSS) ----------
    Process {
        id: fetchProc
        command: ["sh", "-c",
        "y=$(date +%Y); n=$((y+1)); u=https://aa.usno.navy.mil/api; "
        + "for yy in $y $n; do "
        + "printf '\\n##PHASES\\n'; curl -fsS --max-time 20 \"$u/moon/phases/year?year=$yy\"; "
        + "printf '\\n##SEASONS\\n'; curl -fsS --max-time 20 \"$u/seasons?year=$yy&tz=-5&dst=false\"; "
        + "printf '\\n##ECLIPSES\\n'; curl -fsS --max-time 20 \"$u/eclipses/solar/year?year=$yy\"; "
        + "done; "
        + "printf '\\n##RSS\\n'; curl -fsS --max-time 20 \"$1\"; "
        + "printf '\\n'; exit 0",
        "sh",
        "https://in-the-sky.org/rss.php?feed=dfan&latitude=" + root.latitude
        + "&longitude=" + root.longitude + "&timezone=" + root.timezone]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
    }

    function parse(text) {
        const parts = String(text || "").split(/\n##(PHASES|SEASONS|ECLIPSES|RSS)\n/);
        const u = [];
        let phases = 0;
        let gotSky = false;

        for (let i = 1; i + 1 < parts.length; i += 2) {
            const kind = parts[i];
            const bodyText = parts[i + 1].trim();
            if (bodyText === "") continue;
            try {
                if (kind === "PHASES") {
                    const j = JSON.parse(bodyText);
                    for (const p of (j.phasedata || [])) {
                        const name = phaseName(p.phase);
                        if (!name) continue;
                        const hm = String(p.time).split(":");
                        // Hora en UT → hora local del sistema
                        const d = new Date(Date.UTC(p.year, p.month - 1, p.day, +hm[0], +hm[1]));
                        u.push(make(d, name, "moon"));
                        phases++;
                    }
                } else if (kind === "SEASONS") {
                    const j = JSON.parse(bodyText);
                    for (const s of (j.data || [])) {
                        const name = seasonName(s.phenom, s.month);
                        if (!name) continue;
                        const hm = String(s.time).split(":");
                        u.push(make(new Date(s.year, s.month - 1, s.day, +hm[0], +hm[1]), name, "season"));
                    }
                } else if (kind === "ECLIPSES") {
                    const j = JSON.parse(bodyText);
                    for (const e of (j.eclipses_in_year || []))
                        u.push(make(new Date(e.year, e.month - 1, e.day, 12), eclipseName(e.event), "eclipse"));
                } else if (kind === "RSS") {
                    const re = /<item>[\s\S]*?<title>([^<]*)<\/title>/g;
                    let m;
                    while ((m = re.exec(bodyText)) !== null) {
                        gotSky = true;
                        const t = decode(m[1]);
                        const parts2 = t.match(/^(\d{1,2}) (\w{3}) (\d{4})[^:]*:\s*(.+)$/);
                        if (!parts2) continue;
                        const mon = months[parts2[2]];
                        if (!mon) continue;
                        const tr = translate(parts2[4].trim());
                        if (!tr) continue;
                        const e = make(new Date(+parts2[3], mon - 1, +parts2[1], 12), tr.name, tr.kind);
                        sky[e.key + "|" + e.name] = e;
                    }
                }
            } catch (err) {
                // una fuente con respuesta rota no tumba las demás
            }
        }

        // Se borran los eventos de In-The-Sky con más de 60 días
        const limit = Date.now() - 60 * 86400000;
        for (const k in sky)
            if (sky[k].ms < limit) delete sky[k];

            const gotUsno = phases > 0;
        if (gotUsno) usno = u;

        if (gotUsno || gotSky) {
            loaded = true;
            lastFetch = Date.now();
            error = (gotUsno && gotSky) ? "" : "Algunas fuentes no respondieron";
            rebuild();
            saveCache();
            if (!(gotUsno && gotSky)) retryTimer.restart();
        } else {
            error = "Sin conexión con las fuentes astronómicas";
            retryTimer.restart();
        }
    }

    // ---------- Copia en disco ----------
    function saveCache() {
        saveProc.command = ["sh", "-c",
        "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
        "sh", root.cachePath, JSON.stringify({ usno: usno, sky: sky })];
        saveProc.running = true;
    }

    Process { id: saveProc }

    Process {
        id: loadProc
        command: ["sh", "-c", "cat \"$1\" 2>/dev/null; exit 0", "sh", root.cachePath]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.loaded || !this.text) return;   // ya llegaron datos frescos
                try {
                    const j = JSON.parse(this.text);
                    root.usno = j.usno || [];
                    root.sky = j.sky || {};
                    root.rebuild();
                    root.loaded = root.events.length > 0;
                } catch (e) {}
            }
        }
    }

    // ---------- Refresco automático ----------
    Timer {
        interval: 6 * 60 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    Timer {
        id: retryTimer
        interval: 5 * 60 * 1000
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
            if (now - last > 3 * 60 * 1000) root.refreshIfStale();
            last = now;
        }
    }
}
