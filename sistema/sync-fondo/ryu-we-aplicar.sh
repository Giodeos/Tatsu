#!/bin/sh
# Ryu Shell · aplica un fondo de Wallpaper Engine con Waywallen.
# Uso: ryu-we-aplicar.sh VISTA_PREVIA [GUION_PLASMA]
#   VISTA_PREVIA: ruta de la vista previa del fondo (su carpeta tiene project.json)
#   GUION_PLASMA: si no está vacío, se ejecuta primero para poner el plugin de
#                 Waywallen en el escritorio (solo hace falta si no estaba puesto)

dir=${1%/*}
pj="$dir/project.json"
bus=org.waywallen.waywallen.Daemon

aviso() { notify-send 'Ryu Shell' "$1" 2>/dev/null; }

# Archivo principal: scene.pkg si existe; si no, el que diga project.json (video, web)
buscar() {
    if [ -f "$1/scene.pkg" ]; then
        target="$1/scene.pkg"
    else
        f=$(grep -o '"file"[[:space:]]*:[[:space:]]*"[^"]*"' "$1/project.json" 2>/dev/null | head -n 1 | sed 's/.*:[[:space:]]*"\(.*\)"/\1/')
        [ -n "$f" ] && target="$1/$f"
    fi
}
buscar "$dir"
# Preset: variante de otro fondo ("dependency"); se usa el archivo del fondo base
if [ -z "$target" ]; then
    dep=$(grep -o '"dependency"[[:space:]]*:[[:space:]]*"[0-9]*"' "$pj" 2>/dev/null | head -n 1 | sed 's/.*:[[:space:]]*"\(.*\)"/\1/')
    if [ -n "$dep" ]; then
        base="${dir%/*}/$dep"
        if [ -d "$base" ]; then
            buscar "$base"
        else
            aviso "Este fondo es una variante de otro (ID $dep) que no está descargado en Steam."
            exit 0
        fi
    fi
fi
if [ -z "$target" ] || [ ! -e "$target" ]; then
    aviso "Este fondo de Wallpaper Engine no tiene archivo para reproducir."
    exit 0
fi

# El daemon de Waywallen debe estar activo; si no, se arranca sin ventana ni bandeja
if ! busctl --user status "$bus" >/dev/null 2>&1; then
    if ! command -v waywallen >/dev/null 2>&1; then
        aviso "Para fondos de Wallpaper Engine instala Waywallen."
        exit 0
    fi
    nohup waywallen --no-ui --no-tray >/dev/null 2>&1 &
    i=0
    while [ "$i" -lt 20 ]; do
        busctl --user status "$bus" >/dev/null 2>&1 && break
        sleep 0.5
        i=$((i + 1))
    done
fi

# Plugin de Waywallen en el escritorio (con una pausa para que las pantallas se registren)
if [ -n "$2" ]; then
    qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "$2" >/dev/null
    sleep 1.2
fi

log="${XDG_CACHE_HOME:-$HOME/.cache}/ryu-shell/we-error.log"
mkdir -p "${log%/*}"
if ! err=$(busctl --user call "$bus" /org/waywallen/waywallen/Daemon \
    org.waywallen.waywallen.Daemon1 ApplyByFilePath s "$target" 2>&1); then
    printf '%s\n%s\n%s\n\n' "$(date '+%F %T')" "$target" "$err" >> "$log"
    aviso "Waywallen no pudo aplicar este fondo."
fi
exit 0
