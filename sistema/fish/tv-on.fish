function tv-on --description "Enciende la segunda pantalla (monitor o TV) a la derecha de la principal"
    set -l p (__tatsu_pantallas)
    if test (count $p) -lt 3
        echo "Solo hay una pantalla conectada."
        return 1
    end
    # Se quitan las copias: dos pantallas copiándose entre sí dejan a KWin sin imagen
    kscreen-doctor output.$p[1].mirror.none output.$p[2].mirror.none \
        output.$p[1].enable output.$p[2].enable \
        output.$p[1].position.0,0 output.$p[2].position.$p[3],0 \
        output.$p[1].priority.1 output.$p[2].priority.2
end
