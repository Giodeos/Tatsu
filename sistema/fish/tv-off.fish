function tv-off --description "Apaga la segunda pantalla y deja solo la principal"
    set -l p (__tatsu_pantallas)
    if test (count $p) -lt 3
        echo "Solo hay una pantalla conectada."
        return 1
    end
    kscreen-doctor output.$p[1].mirror.none output.$p[2].mirror.none \
        output.$p[1].enable output.$p[1].position.0,0 output.$p[1].priority.1 \
        output.$p[2].disable
end
