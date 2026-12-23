# =====================================================================
#  01 · GRUB: tema de arranque de Tatsu (opcional)
#  Usa grub/ryu_grub_instalar.py (tarea 4.33): se le pasa el tema ya elegido; pregunta título y
#  si mostrar el menú, hace copia de seguridad y ejecuta grub-mkconfig.
# =====================================================================

# En modo suelto (instalar.fish 01) el diseño se elige aquí
if test -f /etc/default/grub; and test -z "$ELEGIDO_GRUB"; and test "$SUELTO" -gt 0
    elegir_grub
    test -n "$ELEGIDO_GRUB"; and test "$ELEGIDO_GRUB" != no; and set -g OPC_GRUB si
end

if not test -f /etc/default/grub
    aviso "Este equipo no usa GRUB: se salta el tema de arranque."
else if test "$OPC_GRUB" = si
    sudo pacman -S --needed --noconfirm python python-pillow
    info "GRUB: pon el título (antes de cambiar nada se hace una copia de seguridad)"
    if python3 $TATSU/grub/ryu_grub_instalar.py --aplicar --tema $ELEGIDO_GRUB
        ok "Tema de GRUB instalado. Lo verás al reiniciar."
    else
        fallo "GRUB: el tema no se instaló; el arranque quedó como estaba. Para volver a la copia: python3 ~/Tatsu/grub/ryu_grub_instalar.py --restaurar"
    end
else
    aviso "GRUB: no elegido, se deja como está."
end
