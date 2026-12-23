function tv-toggle --description "Enciende o apaga la segunda pantalla"
    set -l p (__tatsu_pantallas)
    if test "$p[4]" = true
        tv-off
    else
        tv-on
    end
end
