function ryu --description 'Tatsu: prueba (con mensajes), normal (segundo plano) o defecto (restaura la barra)'
    set -l dir ~/Tatsu
    set -l ajustes ~/.config/tatsu/settings.json

    switch "$argv[1]"
        case prueba
            pkill -x qs; pkill -x quickshell; sleep 1
            env MALLOC_CONF=thp:never,narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0 qs -p $dir

        case normal
            pkill -x qs; pkill -x quickshell; sleep 1
            env MALLOC_CONF=thp:never,narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0 qs -p $dir >/dev/null 2>&1 &
            disown
            echo "Tatsu en segundo plano."

        case defecto
            if not test -f $ajustes
                echo "No existe $ajustes"
                return 1
            end
            sed -i -E 's/"design": *"[^"]*"/"design": "ryuketsu"/; s/"position": *"[^"]*"/"position": "top"/' $ajustes
            echo "Barra por defecto: Ryūketsu arriba."

        case '*'
            echo "Uso:  ryu prueba | ryu normal | ryu defecto"
    end
end
