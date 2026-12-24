#!/bin/sh
# Tatsu · aplica un fondo de Wallpaper Engine con Waywallen.
# Uso: ryu-we-aplicar.sh VISTA_PREVIA [GUION_PLASMA]
#   VISTA_PREVIA: ruta de la vista previa del fondo (su carpeta tiene project.json)
#   GUION_PLASMA: si no está vacío, se ejecuta primero para poner el plugin de
#                 Waywallen en el escritorio (solo hace falta si no estaba puesto)

dir=${1%/*}
pj="$dir/project.json"
bus=org.waywallen.waywallen.Daemon

aviso() { notify-send 'Tatsu' "$1" 2>/dev/null; }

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

# La pantalla de bloqueo muestra este mismo fondo
sh "$(dirname "$0")/ryu-we-bloqueo.sh" "$1" "$target"

# Ajustes de Waywallen para que el bloqueo se anime con este fondo
if command -v waywallen >/dev/null 2>&1; then
    python3 "$(dirname "$0")/ryu-we-preparar.py"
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

log="${XDG_CACHE_HOME:-$HOME/.cache}/tatsu/we-error.log"
mkdir -p "${log%/*}"

orden() {
    busctl --user --timeout=60 call "$bus" /org/waywallen/waywallen/Daemon \
        org.waywallen.waywallen.Daemon1 "$@" 2>&1
}

# Por su número del Workshop sirve para todos los tipos y rutas. Si no lo tiene,
# por archivo; un fondo web se identifica por su carpeta, no por el index.html
id=${dir##*/}
aplicar() {
    case "$id" in
        *[!0-9]*|'') ;;
        *) err=$(orden ApplyByExternalId s "$id") && return 0 ;;
    esac
    err=$(orden ApplyByFilePath s "$target") && return 0
    case "$target" in
        *.html|*.htm) err=$(orden ApplyByFilePath s "${target%/*}") && return 0 ;;
    esac
    return 1
}

if ! aplicar; then
    # Waywallen solo aplica lo que está en su biblioteca: se le registra la carpeta
    # de Steam y se le pide que lea los fondos (la primera vez, o si hay nuevos)
    aqui=$(dirname "$0")
    sh "$aqui/ryu-we-buscar.sh" | (
        set --
        while IFS= read -r d; do set -- "$@" "$d"; done
        python3 "$aqui/ryu-we-registrar.py" "$@"
    ) >> "$log" 2>&1
    if ! aplicar; then
        printf '%s\n%s\n%s\n\n' "$(date '+%F %T')" "$target" "$err" >> "$log"
        aviso "Waywallen no pudo aplicar este fondo."
    fi
fi
exit 0
