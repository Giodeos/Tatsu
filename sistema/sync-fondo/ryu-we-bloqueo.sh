#!/bin/sh
# Tatsu · pone en la pantalla de bloqueo el fondo de Wallpaper Engine activo,
# animado: los de video con Smart Video Wallpaper Reborn y los demás con el
# plugin de Waywallen. Debajo queda una imagen fija por si no están.
# Uso: ryu-we-bloqueo.sh VISTA_PREVIA [ARCHIVO_PRINCIPAL]

vista=$1
[ -f "$vista" ] || exit 0
dir=${vista%/*}
principal=$2
if [ -z "$principal" ]; then
    f=$(grep -o '"file"[[:space:]]*:[[:space:]]*"[^"]*"' "$dir/project.json" 2>/dev/null | head -n 1 | sed 's/.*:[[:space:]]*"\(.*\)"/\1/')
    [ -n "$f" ] && principal="$dir/$f"
fi

cache="${XDG_CACHE_HOME:-$HOME/.cache}/tatsu"
mkdir -p "$cache"
tmp="$cache/bloqueo-we.tmp.jpg"
rm -f "$tmp"

cuadro() { ffmpeg -nostdin -v error -y -ss "$2" -i "$1" -frames:v 1 -q:v 2 "$tmp" 2>/dev/null; [ -s "$tmp" ]; }

# Fondo de video: un cuadro a tamaño completo. Los demás: su vista previa
case "$principal" in
    *.[mM][pP]4|*.[wW][eE][bB][mM]|*.[mM][kK][vV]|*.[mM][oO][vV])
        [ -f "$principal" ] && { cuadro "$principal" 1 || cuadro "$principal" 0; } ;;
esac
# La vista previa se copia tal cual (puede ser jpg, png o gif): sin convertirla
ext=jpg
if [ ! -s "$tmp" ]; then
    ext=${vista##*.}
    cp -f "$vista" "$tmp" || exit 0
fi

# Un nombre distinto por fondo, para que KDE no muestre el anterior
img="$cache/bloqueo-we-${dir##*/}.$ext"
find "$cache" -maxdepth 1 -name 'bloqueo-we-*' ! -name '*.tmp.jpg' -delete
mv -f "$tmp" "$img"

kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.kde.image
for k in Image PreviewImage; do
    kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key "$k" "file://$img"
done

instalado() {
    [ -d "$HOME/.local/share/plasma/wallpapers/$1" ] || [ -d "/usr/share/plasma/wallpapers/$1" ]
}

# Animado: el video con Smart Video; las escenas (o si falta) con Waywallen
id=luisbocanegra.smart.video.wallpaper.reborn
case "$principal" in
    *.[mM][pP]4|*.[wW][eE][bB][mM]|*.[mM][kK][vV]|*.[mM][oO][vV])
        if [ -f "$principal" ] && instalado "$id"; then
            url=$(printf '%s' "file://$principal" | sed 's/%/%25/g; s/#/%23/g; s/?/%3F/g')
            lista=$(python3 -c 'import json,sys; print(json.dumps([{"filename": sys.argv[1], "enabled": True}]))' "$url")
            kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group "$id" --group General --key VideoUrls "$lista"
            kwriteconfig6 --file kscreenlockerrc --group Greeter --group Wallpaper --group "$id" --group General --key ChangeWallpaperMode 0
            kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin "$id"
            exit 0
        fi ;;
esac
if instalado org.waywallen.kde; then
    kwriteconfig6 --file kscreenlockerrc --group Greeter --key WallpaperPlugin org.waywallen.kde
fi
exit 0
