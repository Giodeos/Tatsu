#!/bin/sh
# Ryu Shell · lee las carpetas marcadas del selector de fondos.
# Uso: ryu-we-escanear.sh CARPETA...
# Salida (una línea por fondo):
#   W<TAB>ruta de la vista previa<TAB>título   → fondo de Wallpaper Engine
#   I<TAB>ruta                                 → imagen o video normal
# Un fondo de Wallpaper Engine es una carpeta con project.json. Sus archivos
# internos no se cuentan como imágenes sueltas.
# (Los tipos de archivo deben coincidir con fileTypes de services/Wallpapers.qml)

tmp=$(mktemp) || exit 1
trap 'rm -f "$tmp"' EXIT

find -L "$@" -name project.json -type f 2>/dev/null | while IFS= read -r pj; do
    d=${pj%/*}
    printf '%s/\n' "$d" >> "$tmp"
    preview=$(grep -o '"preview"[[:space:]]*:[[:space:]]*"[^"]*"' "$pj" | head -n 1 | sed 's/.*:[[:space:]]*"\(.*\)"/\1/')
    title=$(grep -o '"title"[[:space:]]*:[[:space:]]*"[^"]*"' "$pj" | head -n 1 | sed 's/.*:[[:space:]]*"\(.*\)"/\1/')
    [ -n "$preview" ] && [ -f "$d/$preview" ] && printf 'W\t%s/%s\t%s\n' "$d" "$preview" "$title"
done

find -L "$@" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \
    -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \) 2>/dev/null \
    | sort -u \
    | awk -v list="$tmp" '
        BEGIN { while ((getline l < list) > 0) dirs[++n] = l }
        { for (i = 1; i <= n; i++) if (index($0, dirs[i]) == 1) next; print "I\t" $0 }'
