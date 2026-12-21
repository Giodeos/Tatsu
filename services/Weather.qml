pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// ============================================================
//  Tatsu · Clima (Open-Meteo, sin clave)
//  · Descarga el clima actual y el pronóstico de hoy y mañana
//  · Se actualiza al arrancar, cada 15 min, al abrir el panel
//    (si pasaron más de 5 min), al volver de suspensión, al
//    cambiar la ciudad y reintenta a los 2 minutos si falla
//  · Si falla conserva los últimos datos buenos
//  · La ciudad sale de settings.json → weather.* (4.20g)
//  · API:
//      Ciudad: city, latitude, longitude, timezone
//      Ahora:  temp, feelsLike (°C) · humidity (%) · wind (km/h)
//              code (WMO) · description · isDay
//      Hoy:    maxToday, minToday (°C) · rainChance (%) · uvMax
//      Mañana: tomorrowMax, tomorrowMin (°C) · tomorrowRain (%)
//              tomorrowCode · tomorrowDescription
//      Estado: loaded / error / lastFetch
//      Weather.refresh() / refreshIfStale()
//      Búsqueda de ciudad (panel de ajustes):
//        Weather.search("nombre") → results: [{ name, label,
//        latitude, longitude, timezone }] · searching · searchError
//        Weather.clearSearch()
//      Vista previa de otra ciudad (panel de ajustes; no toca el clima real):
//        Weather.preview(lat, lon, tz) → previewTemp, previewMax,
//        previewMin, previewDescription · previewLoading · previewError
//        Weather.clearPreview()
// ============================================================

Singleton {
    id: root

    // Ciudad (la guardada en los ajustes; por defecto Cúcuta)
    readonly property string city: Theme.weatherCity
    readonly property real latitude: Theme.weatherLatitude
    readonly property real longitude: Theme.weatherLongitude
    readonly property string timezone: Theme.weatherTimezone

    property bool loaded: false
    property string error: ""
    property double lastFetch: 0      // ms de la última lectura buena

    // ---- Ahora ----
    property int temp: 0
    property int feelsLike: 0
    property int humidity: 0
    property int wind: 0
    property int code: 0
    property bool isDay: true
    readonly property string description: describe(code)

    // ---- Hoy ----
    property int maxToday: 0
    property int minToday: 0
    property int rainChance: 0
    property int uvMax: 0

    // ---- Mañana ----
    property int tomorrowMax: 0
    property int tomorrowMin: 0
    property int tomorrowRain: 0
    property int tomorrowCode: 0
    readonly property string tomorrowDescription: describe(tomorrowCode)

    readonly property string url:
    "https://api.open-meteo.com/v1/forecast"
    + "?latitude=" + latitude
    + "&longitude=" + longitude
    + "&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code,wind_speed_10m,is_day"
    + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,uv_index_max"
    + "&forecast_days=2"
    + "&timezone=" + encodeURIComponent(timezone)

    // Si cambia la ciudad guardada, se descarga de nuevo
    onUrlChanged: {
        fetchProc.running = false;
        Qt.callLater(root.refresh);
    }

    // ---------- Descarga ----------
    function refresh() {
        if (!fetchProc.running) fetchProc.running = true;
    }

    function refreshIfStale() {
        if (Date.now() - lastFetch > 5 * 60 * 1000) refresh();
    }

    Process {
        id: fetchProc
        command: ["curl", "-fsS", "--max-time", "20", root.url]
        stdout: StdioCollector {
            onStreamFinished: root.parse(this.text)
        }
        onExited: code => {
            if (code !== 0) {
                root.error = "Sin conexión con Open-Meteo";
                retryTimer.restart();
            }
        }
    }

    function parse(text) {
        if (!text) return;
        try {
            const j = JSON.parse(text);
            const c = j.current;
            const d = j.daily;
            if (!c || !d || !d.time || d.time.length < 2) throw new Error("sin datos");

            temp = Math.round(c.temperature_2m);
            feelsLike = Math.round(c.apparent_temperature);
            humidity = Math.round(c.relative_humidity_2m);
            wind = Math.round(c.wind_speed_10m);
            code = c.weather_code;
            isDay = c.is_day === 1;

            maxToday = Math.round(d.temperature_2m_max[0]);
            minToday = Math.round(d.temperature_2m_min[0]);
            rainChance = Math.round(d.precipitation_probability_max[0] || 0);
            uvMax = Math.round(d.uv_index_max[0] || 0);

            tomorrowMax = Math.round(d.temperature_2m_max[1]);
            tomorrowMin = Math.round(d.temperature_2m_min[1]);
            tomorrowRain = Math.round(d.precipitation_probability_max[1] || 0);
            tomorrowCode = d.weather_code[1];

            loaded = true;
            error = "";
            lastFetch = Date.now();
        } catch (e) {
            error = "Respuesta no válida de Open-Meteo";
            retryTimer.restart();
        }
    }

    // ---------- Búsqueda de ciudad (buscador de Open-Meteo) ----------
    property var results: []
    property bool searching: false
    property string searchError: ""

    function search(query) {
        const q = (query || "").trim();
        root.results = [];
        root.searchError = "";
        if (q.length < 2) return;
        root.searching = true;
        searchProc.running = false;
        searchProc.command = ["curl", "-fsS", "--max-time", "15",
        "https://geocoding-api.open-meteo.com/v1/search?name=" + encodeURIComponent(q)
        + "&count=5&language=es&format=json"];
        searchProc.running = true;
    }

    function clearSearch() {
        searchProc.running = false;
        root.results = [];
        root.searching = false;
        root.searchError = "";
    }

    function parseSearch(text) {
        if (!text) return;
        root.searching = false;
        try {
            const j = JSON.parse(text);
            const list = (j.results || []).map(r => ({
                name: r.name,
                label: r.name + (r.admin1 ? ", " + r.admin1 : "") + (r.country ? ", " + r.country : ""),
                                                     latitude: r.latitude,
                                                     longitude: r.longitude,
                                                     timezone: r.timezone || "UTC"
            }));
            root.results = list;
            root.searchError = list.length === 0 ? "No encontré esa ciudad" : "";
        } catch (e) {
            root.searchError = "Respuesta no válida del buscador";
        }
    }

    Process {
        id: searchProc
        command: ["true"]
        stdout: StdioCollector {
            onStreamFinished: root.parseSearch(this.text)
        }
        onExited: code => {
            if (code !== 0) {
                root.searching = false;
                root.searchError = "Sin conexión con el buscador";
            }
        }
    }

    // ---------- Vista previa de otra ciudad (panel de ajustes) ----------
    // Consulta aparte: no cambia ninguno de los datos reales de arriba.
    property bool previewLoading: false
    property string previewError: ""
    property int previewTemp: 0
    property int previewMax: 0
    property int previewMin: 0
    property int previewCode: 0
    readonly property string previewDescription: describe(previewCode)

    // Ciudad que se quiere ver ("" = ninguna) y la que está descargando
    property string previewKey: ""
    property string previewStartedKey: ""
    property real previewLat: 0
    property real previewLon: 0
    property string previewTz: "UTC"

    function preview(lat, lon, tz) {
        const key = lat + "," + lon + "," + tz;
        if (key === root.previewKey) return;
        root.previewKey = key;
        root.previewLat = lat;
        root.previewLon = lon;
        root.previewTz = tz;
        root.previewLoading = true;
        root.previewError = "";
        if (!previewProc.running) root.startPreview();
    }

    function startPreview() {
        root.previewStartedKey = root.previewKey;
        previewProc.command = ["curl", "-fsS", "--max-time", "15",
        "https://api.open-meteo.com/v1/forecast"
        + "?latitude=" + root.previewLat
        + "&longitude=" + root.previewLon
        + "&current=temperature_2m,weather_code"
        + "&daily=temperature_2m_max,temperature_2m_min"
        + "&forecast_days=1"
        + "&timezone=" + encodeURIComponent(root.previewTz)];
        previewProc.running = true;
    }

    function clearPreview() {
        root.previewKey = "";
        root.previewLoading = false;
        root.previewError = "";
    }

    function parsePreview(text) {
        // Respuesta de una ciudad que ya no es la elegida: se ignora
        if (!text || root.previewKey === "" || root.previewStartedKey !== root.previewKey) return;
        try {
            const j = JSON.parse(text);
            root.previewTemp = Math.round(j.current.temperature_2m);
            root.previewCode = j.current.weather_code;
            root.previewMax = Math.round(j.daily.temperature_2m_max[0]);
            root.previewMin = Math.round(j.daily.temperature_2m_min[0]);
            root.previewError = "";
        } catch (e) {
            root.previewError = "Respuesta no válida de Open-Meteo";
        }
        root.previewLoading = false;
    }

    Process {
        id: previewProc
        command: ["true"]
        stdout: StdioCollector {
            onStreamFinished: root.parsePreview(this.text)
        }
        onExited: code => {
            // Mientras descargaba, se eligió otra ciudad: se pide la nueva
            if (root.previewKey !== "" && root.previewStartedKey !== root.previewKey) {
                root.startPreview();
                return;
            }
            if (code !== 0 && root.previewKey !== "") {
                root.previewLoading = false;
                root.previewError = "Sin conexión con Open-Meteo";
            }
        }
    }

    // ---------- Códigos WMO → texto ----------
    function describe(c) {
        switch (c) {
            case 0: return "Despejado";
            case 1: return "Mayormente despejado";
            case 2: return "Parcialmente nublado";
            case 3: return "Nublado";
            case 45: case 48: return "Niebla";
            case 51: case 53: case 55: return "Llovizna";
            case 56: case 57: return "Llovizna helada";
            case 61: return "Lluvia ligera";
            case 63: return "Lluvia";
            case 65: return "Lluvia fuerte";
            case 66: case 67: return "Lluvia helada";
            case 71: case 73: case 75: case 77: return "Nieve";
            case 80: return "Chubascos ligeros";
            case 81: return "Chubascos";
            case 82: return "Chubascos fuertes";
            case 85: case 86: return "Chubascos de nieve";
            case 95: return "Tormenta";
            case 96: case 99: return "Tormenta con granizo";
            default: return "Sin datos";
        }
    }

    // ---------- Refresco automático ----------
    Timer {
        interval: 15 * 60 * 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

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
}
