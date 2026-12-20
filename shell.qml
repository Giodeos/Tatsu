//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.theme
import qs.modules.bar
import qs.modules.dock
import qs.widgets

// ============================================================
//  Ryu Shell · Archivo principal
//  Una barra en cada pantalla (KTC y TV). El diseño (Nagare, Shima, Tama
//  o D) y la posición salen de settings.json → "bar".
// ============================================================

ShellRoot {
    Variants {
        model: Quickshell.screens

        Bar {}
    }

    // Dock de apps (opcional, 4.18)
    Dock {}

    // Rueda del dragón (menú de apagado, Super+X)
    PowerMenu {}

    // Selector de fondos (Super+Ctrl+W)
    WallpaperSelector {}

    // Lanzador de apps (Super+Space)
    LauncherWindow {}

    // Visor de atajos (Super+K)
    KeybindsWindow {}

    // Overview de escritorios (Super+Tab)
    OverviewWindow {}

    // Ajustes de Ryu Shell (logo de la barra)
    SettingsWindow {}

    // Rueda de ajustes (atajo, 4.20k)
    SettingsWheel {}

    // Menú de pantallas (Super+P)
    DisplaysMenu {}
    // Transición del Modo Gaming (Super+Ctrl+G)
    GamingTransition {}

    // Aviso de control conectado / desconectado
    ControllerWatcher {}
    GamingPromptWindow {}
}
