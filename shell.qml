//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.theme
import qs.services
import qs.modules.bar
import qs.modules.dock
import qs.widgets

// ============================================================
//  Tatsu · Archivo principal
//  Una barra en cada pantalla (KTC y TV). El diseño (Nagare, Shima, Tama
//  o D) y la posición salen de settings.json → "bar".
//  Las ventanas con LazyLoader se crean al abrirlas y se liberan al
//  cerrarlas (ahorro de memoria, 5.6).
// ============================================================

ShellRoot {
    // MangoRyu en los juegos de Steam (solo actúa si está instalado)
    Component.onCompleted: {
        Quickshell.execDetached(["python3", Quickshell.shellPath("scripts/ryu-mangoryu-steam")]);
        escalaTv();
        PanelLog.start();
    }

    // TV 4K como segunda pantalla: al 100 % (una vez), también si se conecta después
    function escalaTv() {
        Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/ryu-tv-escala")]);
    }

    Connections {
        target: Quickshell
        function onScreensChanged() { escalaTv(); }
    }

    Variants {
        model: Quickshell.screens

        Bar {}
    }

    // Dock de apps (opcional, 4.18)
    Dock {}

    // Rueda del dragón (menú de apagado, Super+X)
    LazyLoader {
        active: Power.needed
        PowerMenu {}
    }

    // Selector de fondos (Super+Ctrl+W)
    LazyLoader {
        active: Wallpapers.needed
        WallpaperSelector {}
    }

    // Lanzador de apps (Super+Space)
    LazyLoader {
        active: Launcher.needed
        LauncherWindow {}
    }

    // Visor de atajos (Super+K)
    LazyLoader {
        active: Keybinds.needed
        KeybindsWindow {}
    }

    // Overview de escritorios (Super+Tab)
    LazyLoader {
        active: Overview.needed
        OverviewWindow {}
    }

    // Ajustes de Tatsu (logo de la barra)
    LazyLoader {
        active: SettingsPanel.needed
        SettingsWindow {}
    }

    // Rueda de ajustes (atajo, 4.20k)
    LazyLoader {
        active: Wheel.needed
        SettingsWheel {}
    }

    // Menú de pantallas (Super+P)
    LazyLoader {
        active: Displays.needed
        DisplaysMenu {}
    }
    // Transición del Modo Gaming (Super+Ctrl+G)
    LazyLoader {
        active: GamingMode.transitionNeeded
        GamingTransition {}
    }

    // Aviso de control conectado / desconectado
    ControllerWatcher {}
    GamingPromptWindow {}
}
