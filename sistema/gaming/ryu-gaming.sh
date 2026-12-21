#!/usr/bin/env bash
# ============================================================
#  Tatsu · Modo Gaming (4.21): ajustes del sistema
#  Uso: ryu-gaming.sh on | off
#  El estado anterior se guarda en memoria (XDG_RUNTIME_DIR),
#  no en el disco, y desaparece al reiniciar.
# ============================================================

estado="${XDG_RUNTIME_DIR:-/tmp}/ryu-gaming.state"
efectos=(blur contrast wobblywindows magiclamp slide)

efecto() {
    qdbus6 org.kde.KWin /Effects "org.kde.kwin.Effects.$1" "$2" 2>/dev/null
}

animaciones() {
    kwriteconfig6 --notify --file kdeglobals --group KDE --key AnimationDurationFactor "$@"
}

# Disposición actual de las pantallas, como órdenes de kscreen-doctor
disposicion() {
    kscreen-doctor -j | jq -r '[.outputs[] | select(.connected) | . as $o
        | "output.\(.name)." as $n
        | if .enabled then
            ($n + "enable"),
            ($n + "mode." + ([.modes[] | select(.id == $o.currentModeId) | .name][0])),
            ($n + "scale.\(.scale)"),
            ($n + "position.\(.pos.x),\(.pos.y)"),
            ($n + "priority.\(.priority)")
          else ($n + "disable") end] | join(" ")'
}

espejos() {
    kscreen-doctor -j | jq -r '[.outputs[] | select((.replicationSource // 0) > 0)
        | "output.\(.name).mirror.none"] | join(" ")'
}

encender() {
    [ -f "$estado" ] && return 0

    pantallas=$(disposicion)
    perfil=$(powerprofilesctl get 2>/dev/null)
    factor=$(kreadconfig6 --file kdeglobals --group KDE --key AnimationDurationFactor)

    cargados=""
    for e in "${efectos[@]}"; do
        if [ "$(efecto isEffectLoaded "$e")" = "true" ]; then
            cargados="$cargados $e"
        fi
    done

    # Sin suspensión ni apagado de pantalla
    setsid systemd-inhibit --what=idle:sleep --who="Tatsu" \
        --why="Modo Gaming" sleep infinity </dev/null >/dev/null 2>&1 &
    inhibidor=$!

    {
        printf 'pantallas=%q\n' "$pantallas"
        printf 'perfil=%q\n' "$perfil"
        printf 'factor=%q\n' "$factor"
        printf 'cargados=%q\n' "$cargados"
        printf 'inhibidor=%q\n' "$inhibidor"
    } > "$estado"

    powerprofilesctl set performance 2>/dev/null
    animaciones 0
    for e in $cargados; do
        efecto unloadEffect "$e" >/dev/null
    done
    balooctl6 suspend >/dev/null 2>&1
}

apagar() {
    [ -f "$estado" ] || return 0
    . "$estado"

    # Pantallas: solo se tocan si cambiaron
    quitar=$(espejos)
    if [ -n "$pantallas" ] && { [ -n "$quitar" ] || [ "$(disposicion)" != "$pantallas" ]; }; then
        kscreen-doctor $quitar $pantallas >/dev/null 2>&1
    fi

    [ -n "$perfil" ] && powerprofilesctl set "$perfil" 2>/dev/null

    if [ -n "$factor" ]; then
        animaciones "$factor"
    else
        animaciones --delete ""
    fi

    for e in $cargados; do
        efecto loadEffect "$e" >/dev/null
    done
    qdbus6 org.kde.KWin /KWin reconfigure

    balooctl6 resume >/dev/null 2>&1
    [ -n "$inhibidor" ] && kill -- "-$inhibidor" 2>/dev/null

    rm -f "$estado"
}

case "$1" in
    on)  encender ;;
    off) apagar ;;
    *)   echo "Uso: $0 on|off"; exit 1 ;;
esac