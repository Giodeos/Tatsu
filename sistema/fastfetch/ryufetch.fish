function ryufetch --description "fastfetch con una imagen al azar de la carpeta Imágenes del usuario"
    # La imagen se prepara (reducida) en segundo plano para la terminal siguiente: así sale al instante
    set -l cache ~/.cache/tatsu/fastfetch
    mkdir -p $cache
    if test "$argv[1]" = --preparar
        __ryufetch_preparar $cache
        return
    end
    if not test -s $cache/siguiente.png
        __ryufetch_preparar $cache
    end
    if test -s $cache/siguiente.png
        set -l actual $cache/actual-$fish_pid.png
        mv -f $cache/siguiente.png $actual
        fastfetch --logo $actual --logo-type kitty $argv
        rm -f $actual
        fish -c "ryufetch --preparar" >/dev/null 2>&1 &
        disown
    else
        fastfetch $argv
    end
end

function __ryufetch_preparar
    set -l dir (xdg-user-dir PICTURES 2>/dev/null)
    if test -z "$dir"; or not test -d "$dir"
        set dir "$HOME/Imágenes"
    end
    set -l images (find -L "$dir" -maxdepth 3 -type f "(" -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" ")" 2>/dev/null)
    test (count $images) -gt 0; or return 1
    set -l tmp $argv[1]/tmp-$fish_pid.png
    magick (random choice $images)"[0]" -auto-orient -resize '900x900>' $tmp 2>/dev/null
    and mv -f $tmp $argv[1]/siguiente.png
    or rm -f $tmp
end
