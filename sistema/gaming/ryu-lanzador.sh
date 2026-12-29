#!/usr/bin/env bash
# ============================================================
#  Tatsu · Modo Gaming (4.21b): lanzador de juegos
#  Uso: ryu-lanzador.sh abrir|cerrar steam|heroic|heronite
#       ryu-lanzador.sh juego   (dice si hay un juego abierto)
# ============================================================

# Pide a KWin que actúe sobre las ventanas de un lanzador
ventana() { # $1 = condición, $2 = acción
    local js="${XDG_RUNTIME_DIR:-/tmp}/ryu-ventana.js"
    local kwin=(qdbus6 org.kde.KWin /Scripting)

    printf 'for (const w of workspace.windowList()) {\n    if (%s) { %s }\n}\n' "$1" "$2" > "$js"
    "${kwin[@]}" org.kde.kwin.Scripting.unloadScript ryu-ventana >/dev/null 2>&1
    "${kwin[@]}" org.kde.kwin.Scripting.loadScript "$js" ryu-ventana >/dev/null
    "${kwin[@]}" org.kde.kwin.Scripting.start
    sleep 0.5
    "${kwin[@]}" org.kde.kwin.Scripting.unloadScript ryu-ventana >/dev/null
}

# Lista las ventanas abiertas: clase|pantalla completa|título
lista() {
    local js="${XDG_RUNTIME_DIR:-/tmp}/ryu-lista.js"
    local kwin=(qdbus6 org.kde.KWin /Scripting)
    local marca="RYUWIN$$x$RANDOM"
    local desde
    desde=$(date '+%Y-%m-%d %H:%M:%S')

    printf 'for (const w of workspace.windowList()) console.info("%s|" + w.resourceClass + "|" + w.fullScreen + "|" + w.caption);\n' "$marca" > "$js"
    "${kwin[@]}" org.kde.kwin.Scripting.unloadScript ryu-lista >/dev/null 2>&1
    "${kwin[@]}" org.kde.kwin.Scripting.loadScript "$js" ryu-lista >/dev/null
    "${kwin[@]}" org.kde.kwin.Scripting.start
    sleep 0.5
    "${kwin[@]}" org.kde.kwin.Scripting.unloadScript ryu-lista >/dev/null
    journalctl --user -b --since "$desde" -o cat | sed -n "s/.*$marca|//p"
}

# Existe si Steam tenía su ventana normal antes de abrir Big Picture
steam_visible="${XDG_RUNTIME_DIR:-/tmp}/ryu-steam-visible"

recordar_steam() {
    local v
    v=$(lista)
    # Si Big Picture ya está abierto, vale lo que se guardó antes
    grep -q '^steam|.*Big Picture' <<<"$v" && return
    if grep -q '^steam|' <<<"$v"; then
        touch "$steam_visible"
    else
        rm -f "$steam_visible"
    fi
}

frente='w.minimized = false; workspace.activeWindow = w;'
heronite='w.resourceClass == "app.heronite.Heronite"'
heroic='w.resourceClass == "heroic"'
bigpicture='w.resourceClass == "steam" && w.caption.indexOf("Big Picture") >= 0'
steam_normal='w.resourceClass == "steam" && w.caption.indexOf("Big Picture") < 0'

# En su propio grupo: así su memoria no se suma a la de Tatsu (5.7)
lanzar() {
    if command -v systemd-run >/dev/null 2>&1; then
        nombre=$(printf '%s' "$1" | sed 's/-/\\x2d/g')
        set -- systemd-run --user --scope --quiet --collect --slice=app.slice \
            --unit="app-$nombre-$$$(date +%s%N).scope" -- "$@"
    fi
    setsid -f "$@" </dev/null >/dev/null 2>&1
}

abrir() {
    case "$1" in
        steam)
            recordar_steam
            if pgrep -x steam >/dev/null; then
                lanzar steam steam://open/bigpicture
                sleep 2
                ventana "$bigpicture" "$frente"
            else
                lanzar steam -gamepadui
            fi ;;
        heroic)
            lanzar heroic --console
            sleep 2
            ventana "$heroic" "$frente" ;;
        heronite)
            # No se duplica; si estaba en la bandeja, reaparece
            lanzar heronite-rs --console
            sleep 2
            ventana "$heronite" "$frente" ;;
    esac
}

# Cierra la ventana sin matar el programa (no corta descargas)
# Heronite necesita «Mantener en la bandeja al cerrar»
cerrar() {
    case "$1" in
        steam)
            pgrep -x steam >/dev/null || return
            lanzar steam steam://close/bigpicture
            # Si no tenías su ventana abierta, se oculta en la bandeja
            if [ ! -f "$steam_visible" ]; then
                sleep 3
                ventana "$steam_normal" 'w.closeWindow();'
            fi ;;
        heroic)   ventana "$heroic" 'w.closeWindow();' ;;
        heronite) ventana "$heronite" 'w.closeWindow();' ;;
    esac
}

# Ventana a pantalla completa que no sea un lanzador ni la shell
pantalla_completa() {
    lista | awk -F'|' '$2 == "true" &&
        $1 !~ /^(app\.heronite\.Heronite|steam|heroic|quickshell|org\.quickshell|plasmashell)$/ { si = 1 }
        END { exit !si }'
}

hay_juego() {
    pgrep -f 'reaper SteamLaunch' >/dev/null ||
    pgrep -f 'proton waitforexitandrun' >/dev/null ||
    pgrep -f '(^|/)umu-run ' >/dev/null ||
    pgrep -x wineserver >/dev/null ||
    pgrep -f '(legendary|gogdl|nile)( .*)? launch ' >/dev/null ||
    pantalla_completa
}

case "$1" in
    abrir)  abrir "$2" ;;
    cerrar) cerrar "$2" ;;
    juego)  if hay_juego; then echo "si"; else echo "no"; fi ;;
    *)      echo "Uso: $0 abrir|cerrar steam|heroic|heronite | juego"; exit 1 ;;
esac
