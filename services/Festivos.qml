pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// ============================================================
//  Tatsu · Festivos de Colombia
//  Se calculan aquí mismo, sin internet, para cualquier año.
//  · Fijos: 1 ene, 1 may, 20 jul, 7 ago, 8 dic, 25 dic.
//  · Ley Emiliani (Ley 51 de 1983): pasan al lunes siguiente
//    6 ene, 19 mar, 29 jun, 15 ago, 12 oct, 1 nov y 11 nov.
//  · Según la Pascua: Jueves y Viernes Santo, Ascensión (+43),
//    Corpus Christi (+64) y Sagrado Corazón (+71), en lunes.
//  Uso:
//    Festivos.nameOf(fecha)        → nombre, o "" si no es festivo
//    Festivos.upcoming(fecha, n)   → los n festivos siguientes
//    Festivos.weekNumber(fecha)    → número de semana (ISO)
//    Festivos.daysBetween(a, b)    → días de a hasta b
// ============================================================

Singleton {
    id: root

    // Un cálculo por año; se guarda para no repetirlo
    property var cache: ({})

    // Clave numérica de un día: 20261208 (mes 0-11 → 1-12)
    function keyOf(date) {
        return date.getFullYear() * 10000 + (date.getMonth() + 1) * 100 + date.getDate();
    }

    function plusDays(date, n) {
        return new Date(date.getFullYear(), date.getMonth(), date.getDate() + n);
    }

    // Lunes siguiente (si ya es lunes, se queda)
    function nextMonday(date) {
        return root.plusDays(date, (8 - date.getDay()) % 7);
    }

    // Domingo de Pascua (calendario gregoriano)
    function easter(y) {
        const a = y % 19, b = Math.floor(y / 100), c = y % 100;
        const d = Math.floor(b / 4), e = b % 4;
        const f = Math.floor((b + 8) / 25), g = Math.floor((b - f + 1) / 3);
        const h = (19 * a + b - d - g + 15) % 30;
        const i = Math.floor(c / 4), k = c % 4;
        const l = (32 + 2 * e + 2 * i - h - k) % 7;
        const m = Math.floor((a + 11 * h + 22 * l) / 451);
        const n = h + l - 7 * m + 114;
        return new Date(y, Math.floor(n / 31) - 1, (n % 31) + 1);
    }

    function yearData(y) {
        if (root.cache[y]) return root.cache[y];

        const list = [];
        function add(date, name) {
            list.push({ date: date, name: name, key: root.keyOf(date) });
        }

        // Fijos
        add(new Date(y, 0, 1), "Año Nuevo");
        add(new Date(y, 4, 1), "Día del Trabajo");
        add(new Date(y, 6, 20), "Día de la Independencia");
        add(new Date(y, 7, 7), "Batalla de Boyacá");
        add(new Date(y, 11, 8), "Inmaculada Concepción");
        add(new Date(y, 11, 25), "Navidad");

        // Ley Emiliani: al lunes siguiente
        add(root.nextMonday(new Date(y, 0, 6)), "Reyes Magos");
        add(root.nextMonday(new Date(y, 2, 19)), "San José");
        add(root.nextMonday(new Date(y, 5, 29)), "San Pedro y San Pablo");
        add(root.nextMonday(new Date(y, 7, 15)), "Asunción de la Virgen");
        add(root.nextMonday(new Date(y, 9, 12)), "Día de la Raza");
        add(root.nextMonday(new Date(y, 10, 1)), "Todos los Santos");
        add(root.nextMonday(new Date(y, 10, 11)), "Independencia de Cartagena");

        // Según la Pascua
        const e = root.easter(y);
        add(root.plusDays(e, -3), "Jueves Santo");
        add(root.plusDays(e, -2), "Viernes Santo");
        add(root.plusDays(e, 43), "Ascensión del Señor");
        add(root.plusDays(e, 64), "Corpus Christi");
        add(root.plusDays(e, 71), "Sagrado Corazón");

        list.sort((p, q) => p.key - q.key);
        const map = {};
        for (let j = 0; j < list.length; j++) map[list[j].key] = list[j].name;

        root.cache[y] = { list: list, map: map };
        return root.cache[y];
    }

    function nameOf(date) {
        const name = root.yearData(date.getFullYear()).map[root.keyOf(date)];
        return name ? name : "";
    }

    function isHoliday(date) {
        return root.nameOf(date) !== "";
    }

    // Festivos desde "from" (incluido) en adelante
    function upcoming(from, count) {
        const k = root.keyOf(from);
        const out = [];
        for (let y = from.getFullYear(); out.length < count && y <= from.getFullYear() + 1; y++) {
            const list = root.yearData(y).list;
            for (let j = 0; j < list.length && out.length < count; j++) {
                if (list[j].key >= k) out.push(list[j]);
            }
        }
        return out;
    }

    // Número de semana ISO (la semana empieza el lunes)
    function weekNumber(date) {
        const d = new Date(Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()));
        const day = d.getUTCDay() || 7;
        d.setUTCDate(d.getUTCDate() + 4 - day);
        const start = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
        return Math.ceil(((d - start) / 86400000 + 1) / 7);
    }

    function daysBetween(a, b) {
        const ua = Date.UTC(a.getFullYear(), a.getMonth(), a.getDate());
        const ub = Date.UTC(b.getFullYear(), b.getMonth(), b.getDate());
        return Math.round((ub - ua) / 86400000);
    }
}