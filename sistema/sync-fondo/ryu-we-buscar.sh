#!/bin/sh
# Ryu Shell · busca las carpetas de Wallpaper Engine (Workshop de Steam).
# Mira las ubicaciones habituales de Steam (normal y Flatpak) y las bibliotecas
# extra que Steam tenga anotadas. Imprime las que existen, sin repetir.

app=431960
for s in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.steam/root" \
         "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam"; do
    [ -d "$s/steamapps" ] || continue
    printf '%s\n' "$s/steamapps/workshop/content/$app"
    vdf="$s/steamapps/libraryfolders.vdf"
    [ -f "$vdf" ] && grep -o '"path"[[:space:]]*"[^"]*"' "$vdf" \
        | sed "s|.*\"\([^\"]*\)\"\$|\1/steamapps/workshop/content/$app|"
done | while IFS= read -r d; do
    [ -d "$d" ] && readlink -f "$d"
done | sort -u
