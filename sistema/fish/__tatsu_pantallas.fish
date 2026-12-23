function __tatsu_pantallas --description "Principal, segunda pantalla, ancho de la principal y si la segunda está encendida"
    # Principal: la que recuerda el menú de pantallas (Super+P); si no hay, la de KDE
    set -l guardada (kreadconfig6 --file ryu-displays --group main --key primary 2>/dev/null)
    kscreen-doctor -j 2>/dev/null | jq -r --arg g "$guardada" '
        [.outputs[] | select(.connected)] as $o
        | ($o | sort_by(if .name == $g then 0 elif .enabled and .priority > 0 then .priority else 99 end)) as $s
        | $s[0] as $p | $s[1] as $q
        | ($p.currentModeId // ($p.preferredModes // [])[0]) as $id
        | (($p.modes | map(select(.id == $id))[0]) // $p.modes[0]) as $m
        | $p.name, (if $q then $q.name, ($m.size.width / $p.scale | ceil), $q.enabled else empty end)'
end
