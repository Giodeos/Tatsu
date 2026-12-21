pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Datos del sistema (CPU, GPU, RAM, NVMe)
//  Lee directo de /proc y /sys, sin programas externos.
//  Solo mide mientras alguien lo usa (users > 0), cada 2 s.
//  Los sensores se buscan por nombre (k10temp, amdgpu, nvme,
//  spd5118), porque los números hwmonN cambian al reiniciar.
//  Uso:  SystemStats.users++ al abrir, SystemStats.users-- al cerrar.
// ============================================================

Singleton {
    id: root

    // ---------- Control ----------
    property int users: 0
    readonly property bool active: root.users > 0
    property int interval: 2000

    // ---------- Resultados ----------
    property real cpuUsage: 0        // 0..1
    property real cpuTemp: 0         // °C
    property real gpuUsage: 0        // 0..1
    property real gpuTemp: 0         // °C
    property real ramUsage: 0        // 0..1
    property real ramUsedGiB: 0
    property real ramTotalGiB: 0
    property real ramTemp: 0         // °C (el módulo más caliente)
    property real nvmeTemp: 0        // °C

    // ---------- Rutas de sensores (se llenan al iniciar) ----------
    property string cpuHwmon: ""
    property string gpuHwmon: ""
    property string nvmeHwmon: ""
    property var ramHwmons: []

    property real lastTotal: 0
    property real lastIdle: 0

    // Busca cada sensor por su nombre
    Process {
        running: true
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do echo \"$h $(cat $h/name)\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const ram = [];
                const lines = this.text.trim().split("\n");
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split(" ");
                    const path = parts[0];
                    const name = parts[1];
                    if (name === "k10temp" || name === "coretemp") root.cpuHwmon = path;
                    else if (name === "amdgpu") root.gpuHwmon = path;
                    else if (name === "nvme" && root.nvmeHwmon === "") root.nvmeHwmon = path;
                    else if (name === "spd5118" || name === "jc42") ram.push(path);
                }
                root.ramHwmons = ram;
            }
        }
    }

    // ---------- Archivos que se leen ----------
    FileView { id: statFile; path: "/proc/stat"; blockLoading: true; printErrors: false }
    FileView { id: memFile; path: "/proc/meminfo"; blockLoading: true; printErrors: false }
    FileView { id: cpuTempFile; path: root.cpuHwmon ? root.cpuHwmon + "/temp1_input" : ""; blockLoading: true; printErrors: false }
    FileView { id: gpuTempFile; path: root.gpuHwmon ? root.gpuHwmon + "/temp1_input" : ""; blockLoading: true; printErrors: false }
    FileView { id: gpuBusyFile; path: root.gpuHwmon ? root.gpuHwmon + "/device/gpu_busy_percent" : ""; blockLoading: true; printErrors: false }
    FileView { id: nvmeTempFile; path: root.nvmeHwmon ? root.nvmeHwmon + "/temp1_input" : ""; blockLoading: true; printErrors: false }
    FileView { id: ram0File; path: root.ramHwmons.length > 0 ? root.ramHwmons[0] + "/temp1_input" : ""; blockLoading: true; printErrors: false }
    FileView { id: ram1File; path: root.ramHwmons.length > 1 ? root.ramHwmons[1] + "/temp1_input" : ""; blockLoading: true; printErrors: false }

    Timer {
        interval: root.interval
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: root.update()
    }

    // ---------- Lectura ----------
    function readNumber(file) {
        if (file.path === "") return 0;
        file.reload();
        const n = parseFloat(file.text());
        return isNaN(n) ? 0 : n;
    }

    function update() {
        // CPU: uso desde /proc/stat (diferencia entre lecturas)
        statFile.reload();
        const cpu = statFile.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
        if (cpu.length >= 4) {
            const idle = cpu[3] + (cpu[4] || 0);
            const total = cpu.reduce((a, b) => a + b, 0);
            const dTotal = total - root.lastTotal;
            const dIdle = idle - root.lastIdle;
            if (root.lastTotal > 0 && dTotal > 0)
                root.cpuUsage = Math.max(0, Math.min(1, 1 - dIdle / dTotal));
            root.lastTotal = total;
            root.lastIdle = idle;
        }

        // RAM: total y disponible desde /proc/meminfo
        memFile.reload();
        const mem = memFile.text();
        const totalMatch = mem.match(/MemTotal:\s+(\d+)/);
        const availMatch = mem.match(/MemAvailable:\s+(\d+)/);
        if (totalMatch && availMatch) {
            const totalKiB = Number(totalMatch[1]);
            const usedKiB = totalKiB - Number(availMatch[1]);
            root.ramTotalGiB = totalKiB / 1048576;
            root.ramUsedGiB = usedKiB / 1048576;
            root.ramUsage = usedKiB / totalKiB;
        }

        // Temperaturas (vienen en milésimas de grado) y uso de GPU
        root.cpuTemp = root.readNumber(cpuTempFile) / 1000;
        root.gpuTemp = root.readNumber(gpuTempFile) / 1000;
        root.gpuUsage = root.readNumber(gpuBusyFile) / 100;
        root.nvmeTemp = root.readNumber(nvmeTempFile) / 1000;
        root.ramTemp = Math.max(root.readNumber(ram0File), root.readNumber(ram1File)) / 1000;
    }
}