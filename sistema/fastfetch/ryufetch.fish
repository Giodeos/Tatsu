function ryufetch --description "fastfetch con una imagen al azar de la carpeta Imágenes del usuario"
    set -l dir (xdg-user-dir PICTURES 2>/dev/null)
    if test -z "$dir"; or not test -d "$dir"
        set dir "$HOME/Imágenes"
    end
    set -l images (find -L "$dir" -maxdepth 3 -type f "(" -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" ")" 2>/dev/null)
    if test (count $images) -gt 0
        fastfetch --logo (random choice $images) --logo-type kitty $argv
    else
        fastfetch $argv
    end
end
