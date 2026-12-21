#!/usr/bin/env bash
# Ryu 4.22 · Sincroniza el fondo de KDE con los colores de Tatsu (matugen)

RC="$HOME/.config/plasma-org.kde.plasma.desktop-appletsrc"
SETTINGS="$HOME/.config/tatsu/settings.json"
[ -f "$SETTINGS" ] || SETTINGS="$HOME/Tatsu/config/settings.json"
COLORS="$HOME/.config/tatsu/colors.json"
STATE="$HOME/.local/state/tatsu/sync-fondo-last"

# Espera a que KDE termine de escribir el archivo
sleep 2

# Contenedor del escritorio de la pantalla principal
ID=$(awk '/^\[/ {if (id!="" && ls=="0" && pl=="org.kde.plasma.folder") print id; id=""; ls=""; pl=""} /^\[Containments\]\[[0-9]+\]$/ {id=$0; gsub(/[^0-9]/,"",id)} /^lastScreen=/ {ls=substr($0,12)} /^plugin=/ {pl=substr($0,8)} END {if (id!="" && ls=="0" && pl=="org.kde.plasma.folder") print id}' "$RC" | head -n 1)
[ -z "$ID" ] && { echo "ryu-sync-fondo: no se encontró el contenedor"; exit 0; }

# Imagen del fondo actual (de un video, KDE guarda su miniatura)
IMG=$(kreadconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$ID" --group Wallpaper --group org.kde.image --group General --key Image)
IMG="${IMG#file://}"
if [ ! -f "$IMG" ]; then
    IMG=$(printf '%b' "$(printf '%s' "$IMG" | sed 's/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')")
fi
[ -f "$IMG" ] || { echo "ryu-sync-fondo: la imagen no existe: $IMG"; exit 0; }

# Si ya se procesó este fondo, no hacer nada
mkdir -p "$(dirname "$STATE")"
[ "$(cat "$STATE" 2>/dev/null)" = "$IMG" ] && exit 0
printf '%s' "$IMG" > "$STATE"

# Si el selector acaba de pintar los colores (hace menos de 5 s), no repetir
if [ -f "$COLORS" ] && [ $(( $(date +%s) - $(stat -c %Y "$COLORS") )) -lt 5 ]; then
    exit 0
fi

# Esquema e índice desde settings.json (por defecto: vibrant, 3)
SCHEME=$(jq -r '.appearance.matugenScheme // "vibrant"' "$SETTINGS" 2>/dev/null)
INDEX=$(jq -r '.wallpaper.colorIndex // 0' "$SETTINGS" 2>/dev/null)
[ -z "$SCHEME" ] && SCHEME="vibrant"
[ -z "$INDEX" ] && INDEX=0

echo "ryu-sync-fondo: $IMG (scheme-$SCHEME, índice $INDEX)"
"$(dirname "$0")/ryu-matugen.sh" "$IMG" "$SCHEME" "$INDEX"
"$(dirname "$0")/ryu-esquema-kde.sh"
