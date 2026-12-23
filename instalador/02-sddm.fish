# =====================================================================
#  02 · SDDM: pantalla de inicio de sesión de Tatsu (opcional)
#  Usa sddm/instalar-sddm.fish (tarea 4.34): instala dependencias,
#  copia el diseño elegido y aplica el fondo elegido (instalador/disenos.fish),
#  activa SDDM y desactiva Plasma Login Manager.
# =====================================================================

if test -z "$ELEGIDO_SDDM"; and test "$SUELTO" -gt 0
    elegir_sddm
    test -n "$ELEGIDO_SDDM"; and test "$ELEGIDO_SDDM" != no; and set -g OPC_SDDM si
end
if test "$OPC_SDDM" = si
    if test -z "$ELEGIDO_FONDO"; and string match -q 'ryu-*' -- $ELEGIDO_SDDM
        elegir_fondo
    end
    if string match -q 'qylock:*' -- $ELEGIDO_SDDM
        info "Bajando el diseño elegido de qylock"
        qylock_bajar (string replace 'qylock:' '' -- $ELEGIDO_SDDM); or aviso "qylock no bajó: se usará Panel lateral"
    end
    info "SDDM: instalando el diseño elegido"
    if env TATSU_SDDM_ACTIVAR=1 TATSU_SDDM_ESTILO=$ELEGIDO_SDDM TATSU_QYLOCK=$QYLOCK_DIR TATSU_SDDM_FONDO=$ELEGIDO_FONDO fish $TATSU/sddm/instalar-sddm.fish
        ok "SDDM instalado y activado. Lo verás en el próximo reinicio."
    else
        fallo "SDDM: algo falló; el inicio de sesión quedó como estaba. Para reintentar: fish ~/Tatsu/sddm/instalar-sddm.fish"
    end
else
    aviso "SDDM: no elegido, se deja el inicio de sesión de KDE."
end
