# =====================================================================
#  01 · GRUB: tema de arranque de Tatsu (opcional)
#  Usa grub/ryu_grub_instalar.py (tarea 4.33): pregunta tema, título y
#  si mostrar el menú, hace copia de seguridad y ejecuta grub-mkconfig.
# =====================================================================

if not test -f /etc/default/grub
    aviso "Este equipo no usa GRUB: se salta el tema de arranque."
else if quiere OPC_GRUB "¿Instalar un tema de Tatsu para el GRUB (menú de arranque)?"
    if not command -q python3
        sudo pacman -S --needed --noconfirm python
    end
    info "GRUB: elige el tema y el título (antes de cambiar nada se hace una copia de seguridad)"
    if python3 $TATSU/grub/ryu_grub_instalar.py --aplicar
        ok "Tema de GRUB instalado. Lo verás al reiniciar."
    else
        fallo "GRUB: el tema no se instaló; el arranque quedó como estaba. Para volver a la copia: python3 ~/Tatsu/grub/ryu_grub_instalar.py --restaurar"
    end
else
    aviso "GRUB: no elegido, se deja como está."
end
