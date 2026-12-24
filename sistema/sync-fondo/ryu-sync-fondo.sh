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

# Con Wallpaper Engine, KDE conserva la ruta de una imagen anterior: no sirve
PLUGIN=$(kreadconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$ID" --key wallpaperplugin)
if [ "$PLUGIN" = org.waywallen.kde ]; then
    sh "$(dirname "$0")/ryu-we-bloqueo.sh" "$(cat "$HOME/.local/state/tatsu/wallpaper" 2>/dev/null)"
    exit 0
fi

# Con un video propio, el bloqueo usa el mismo video animado
VP=luisbocanegra.smart.video.wallpaper.reborn
if [ "$PLUGIN" = "$VP" ]; then
    VIDEOS=$(kreadconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$ID" --group Wallpaper --group "$VP" --group General --key VideoUrls)
    if [ -n "$VIDEOS" ]; then
        kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group "$VP" --group General --key VideoUrls "$VIDEOS"
        kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group "$VP" --group General --key ChangeWallpaperMode 0
        kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin "$VP"
    fi
fi

# Imagen del fondo actual (de un video, KDE guarda su miniatura)
IMG=$(kreadconfig6 --file plasma-org.kde.plasma.desktop-appletsrc --group Containments --group "$ID" --group Wallpaper --group org.kde.image --group General --key Image)
IMG="${IMG#file://}"
if [ ! -f "$IMG" ]; then
    IMG=$(printf '%b' "$(printf '%s' "$IMG" | sed 's/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')")
fi
# Instalación nueva: KDE no guarda ruta (usa el fondo del tema global) o guarda la carpeta de un fondo de KDE
if [ -z "$IMG" ]; then
    LNF=$(kreadconfig6 --file kdeglobals --group KDE --key LookAndFeelPackage --default org.kde.breeze.desktop)
    IMG=$(kreadconfig6 --file "/usr/share/plasma/look-and-feel/$LNF/contents/defaults" --group Wallpaper --key Image)
    [ -n "$IMG" ] && [ "${IMG#/}" = "$IMG" ] && IMG="/usr/share/wallpapers/$IMG"
fi
if [ -d "$IMG" ]; then
    IMG=$(find "$IMG"/contents/images_dark "$IMG"/contents/images -type f 2>/dev/null | sort -V | tail -n 1)
fi
[ -f "$IMG" ] || { echo "ryu-sync-fondo: la imagen no existe: $IMG"; exit 0; }

# La pantalla de bloqueo de KDE usa el mismo fondo (los fondos propios de KDE se dejan como están)
case "$PLUGIN:$IMG" in
    "$VP":*|*:/usr/share/wallpapers/*) ;;
    *)
        LOCK=(--file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General)
        if [ "$(kreadconfig6 "${LOCK[@]}" --key Image)" != "file://$IMG" ] \
            || [ "$(kreadconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin --default org.kde.image)" != org.kde.image ]; then
            kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
            kwriteconfig6 "${LOCK[@]}" --key Image "file://$IMG"
            kwriteconfig6 "${LOCK[@]}" --key PreviewImage "file://$IMG"
        fi ;;
esac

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
