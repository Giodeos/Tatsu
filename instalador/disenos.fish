# Tatsu · elección de diseños de SDDM y GRUB con vista previa (lo carga instalar.fish)
# Temas de terceros: se usa una versión fija de qylock (GPL-3.0), no la última.
set -g QYLOCK_REPO https://github.com/Darkkal44/qylock
set -g QYLOCK_VERSION 4bf1400a0383695fb6d3e12b28c35f996a3db9a4
set -g QYLOCK_DIR $HOME/.cache/tatsu/qylock

function preparar_vistas
    command -q chafa; and return 0
    info "Instalando chafa (muestra las vistas previas en la terminal)"
    sudo pacman -S --needed --noconfirm chafa; or aviso "Sin chafa: no se verán las imágenes"
end

function qylock_bajar
    # qylock_bajar [tema]: solo las vistas previas y, si se indica, ese tema completo
    set -l patrones '/themes/**/preview.jpg'
    test -n "$argv[1]"; and set -a patrones "/themes/$argv[1]/"
    if not test -d $QYLOCK_DIR/.git
        mkdir -p $QYLOCK_DIR
        git -C $QYLOCK_DIR init -q; and git -C $QYLOCK_DIR remote add origin $QYLOCK_REPO; or return 1
    end
    git -C $QYLOCK_DIR sparse-checkout set --no-cone $patrones; or return 1
    git -C $QYLOCK_DIR fetch -q --depth 1 --filter=blob:none origin $QYLOCK_VERSION; or return 1
    git -C $QYLOCK_DIR checkout -q $QYLOCK_VERSION
end

function elegir_sddm
    # deja la elección en ELEGIDO_SDDM: ryu-panel | ryu-centro | qylock:<tema> | no
    preparar_vistas
    set -l ops "ryu-panel|Tatsu · Panel lateral|$TATSU/sddm/ryu-panel/Previews/vista.jpg" \
        "ryu-centro|Tatsu · Centrado|$TATSU/sddm/ryu-centro/Previews/vista.jpg"
    echo "  Hay además más de 40 diseños de Darkkal44/qylock. Son de otra persona y su código"
    echo "  se ejecuta en la pantalla donde escribes la contraseña."
    if pregunta "¿Verlos también? (se bajan solo las vistas previas)" n
        info "Bajando las vistas previas de qylock"
        if qylock_bajar
            for p in (find $QYLOCK_DIR/themes -name preview.jpg | sort)
                set -l t (path dirname $p | string replace "$QYLOCK_DIR/themes/" "")
                set -a ops "qylock:$t|qylock · $t|$p"
            end
        else
            aviso "No se pudo bajar qylock: quedan los diseños de Tatsu"
        end
    end
    set -a ops "no|Dejar el inicio de sesión de KDE|"
    set -l sal (mktemp)
    python3 $TATSU/instalador/selector.py --titulo "SDDM · elige el diseño (inicio de sesión)" \
        --salida $sal $argv $ops
    set -l r $status
    set -g ELEGIDO_SDDM (cat $sal)
    rm -f $sal
    return $r
end

function elegir_grub
    # deja la elección en ELEGIDO_GRUB: Ryu_Grub_0N | no
    preparar_vistas
    set -l nombres "Ryū · dragón con tarjeta de vidrio" "Nagare · dragón a pantalla completa" \
        "Shima · islas con el dragón a la izquierda" "Arcade · laberinto retro" "Obsidiana · minimalista"
    set -l ops
    for i in (seq 5)
        set -a ops "Ryu_Grub_0$i|$nombres[$i]|$TATSU/grub/previews/Ryu_Grub_0$i.png"
    end
    set -a ops "no|Dejar el GRUB como está|"
    set -l sal (mktemp)
    python3 $TATSU/instalador/selector.py --titulo "GRUB · elige el diseño (menú de arranque)" \
        --salida $sal $argv $ops
    set -l r $status
    set -g ELEGIDO_GRUB (cat $sal)
    rm -f $sal
    return $r
end

function elegir_fondo
    # deja en ELEGIDO_FONDO la ruta elegida, "OTRO" (ruta escrita a mano) o "no"
    set -l dir (xdg-user-dir PICTURES 2>/dev/null; or echo $HOME/Imágenes)
    set -l ops
    if test -d $dir
        for f in (find $dir -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' \) ! -name '*|*' | sort)
            set -a ops "$f|"(string replace "$dir/" "" -- $f)"|$f"
        end
    end
    set -a ops "OTRO|Otro archivo mío (escribir la ruta)|" "no|No cambiar el fondo|"
    set -l sal (mktemp)
    python3 $TATSU/instalador/selector.py --titulo "SDDM · elige el fondo (tus imágenes y videos)" \
        --salida $sal $argv $ops
    set -l r $status
    set -g ELEGIDO_FONDO (cat $sal)
    rm -f $sal
    if test $r -eq 0; and test "$ELEGIDO_FONDO" = OTRO
        read -g -P "  Ruta completa de tu imagen o video: " ELEGIDO_FONDO
        test -f "$ELEGIDO_FONDO"; or begin
            aviso "Ese archivo no existe: no se cambia el fondo"
            set -g ELEGIDO_FONDO no
        end
    end
    return $r
end
