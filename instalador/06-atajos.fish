# =====================================================================
#  06 · Atajos de teclado
#  Aplica kde/keybinds.conf con scripts/ryu-keybinds (tarea 4.32):
#  crea los lanzadores net.local.ryu-*.desktop con la ruta del usuario,
#  quita teclas a KDE (KRunner, Cambiar pantalla, Vista de cuadrícula…)
#  y asigna las de Tatsu. Si falta una app (p. ej. Opera GX), solo avisa.
# =====================================================================

info "Atajos: revisando kde/keybinds.conf"
if not python3 $TATSU/scripts/ryu-keybinds check
    fallo "Atajos: kde/keybinds.conf tiene errores (mira los mensajes de arriba); no se aplicaron"
else
    # Krohnkite registra sus acciones al cargar; sin eso KDE no acepta sus atajos
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
    qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start >/dev/null 2>&1
    for i in (seq 15)
        grep -q '^KrohnkiteToggleFloat=' ~/.config/kglobalshortcutsrc 2>/dev/null; and break
        sleep 1
    end
    info "Atajos: aplicando a KDE"
    set -l salida (python3 $TATSU/scripts/ryu-keybinds apply 2>&1)
    printf '%s\n' $salida >> $LOG
    set -l resumen (string match -r 'Listo: .*' -- $salida)
    set -l faltan (string match -r '⚠ .*' -- $salida)
    for f in $faltan
        aviso (string sub -s 3 -- $f)
    end
    if string match -q '*0 con problema*' -- "$resumen"
        ok "Atajos: $resumen"
    else if test -n "$resumen"
        for f in (string match -r '✘ .*' -- $salida)
            aviso "Atajo sin aplicar: "(string sub -s 3 -- $f)
        end
        aviso "Atajos: $resumen (los que fallan suelen ser de apps que no tienes instaladas)"
    else
        fallo "Atajos: ryu-keybinds no terminó; revisa $LOG"
    end
end

manual "Si tienes un teclado EPOMAKER, sus teclas Fn se programan en su propio programa (el instalador no lo hace)."
