pragma Singleton

import QtQuick
import Quickshell

// ============================================================
//  Tatsu · Fase lunar (cálculo local, sin internet)
//  · Usa la luna nueva del 6 ene 2000 18:14 UTC como referencia
//    y el mes sinódico medio (29.53 días)
//  · Es un cálculo promedio: la fase real puede diferir hasta
//    medio día (las fechas exactas de las fases principales las
//    dará USNO más adelante)
//  · API (todas reciben una fecha; sin argumento usan hoy):
//      Moon.ageOf(fecha)           → día del ciclo, 0 a 29.5
//      Moon.fractionOf(fecha)      → 0 a 1 (0 = nueva, 0.5 = llena)
//      Moon.illuminationOf(fecha)  → 0 a 1 (parte iluminada)
//      Moon.nameOf(fecha)          → "Luna llena", "Creciente"…
//      Moon.isWaxing(fecha)        → true si va en aumento
//  · Propiedades de hoy (se actualizan solas):
//      Moon.age / fraction / illumination / name / waxing
// ============================================================

Singleton {
    id: root

    readonly property real synodic: 29.530588853
    readonly property real refJd: 2451550.1      // luna nueva 2000-01-06 18:14 UTC

    property var now: new Date()

    readonly property real age: ageOf(now)
    readonly property real fraction: fractionOf(now)
    readonly property real illumination: illuminationOf(now)
    readonly property string name: nameOf(now)
    readonly property bool waxing: isWaxing(now)

    // ---------- Cálculo ----------
    // Toma el mediodía local de ese día, para que la fase sea la del día completo
    function ageOf(date) {
        const d = date ? new Date(date) : new Date();
        d.setHours(12, 0, 0, 0);
        const jd = d.getTime() / 86400000 + 2440587.5;
        let a = (jd - refJd) % synodic;
        if (a < 0) a += synodic;
        return a;
    }

    function fractionOf(date) {
        return ageOf(date) / synodic;
    }

    function illuminationOf(date) {
        return (1 - Math.cos(2 * Math.PI * fractionOf(date))) / 2;
    }

    function isWaxing(date) {
        return fractionOf(date) < 0.5;
    }

    function nameOf(date) {
        const f = fractionOf(date);
        if (f < 0.03 || f > 0.97) return "Luna nueva";
        if (f < 0.22) return "Creciente";
        if (f < 0.28) return "Cuarto creciente";
        if (f < 0.47) return "Gibosa creciente";
        if (f < 0.53) return "Luna llena";
        if (f < 0.72) return "Gibosa menguante";
        if (f < 0.78) return "Cuarto menguante";
        return "Menguante";
    }

    // Se actualiza cada 10 minutos (cubre el cambio de día)
    Timer {
        interval: 10 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }
}
