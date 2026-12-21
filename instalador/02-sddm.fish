# =====================================================================
#  02 · SDDM: pantalla de inicio de sesión de Tatsu (opcional)
#  Usa sddm/instalar-sddm.fish (tarea 4.34): instala dependencias,
#  copia los estilos ryu-panel y ryu-centro, pregunta estilo y fondo,
#  activa SDDM y desactiva Plasma Login Manager.
# =====================================================================

if quiere OPC_SDDM "¿Usar SDDM con un diseño de Tatsu como pantalla de inicio de sesión?"
    info "SDDM: elige el estilo y un fondo de tu carpeta Imágenes"
    echo "  (si aún no copiaste tus fondos, deja la ruta vacía: el fondo se puede poner después)"
    if env TATSU_SDDM_ACTIVAR=1 fish $TATSU/sddm/instalar-sddm.fish
        ok "SDDM instalado y activado. Lo verás en el próximo reinicio."
    else
        fallo "SDDM: algo falló; el inicio de sesión quedó como estaba. Para reintentar: fish ~/Tatsu/sddm/instalar-sddm.fish"
    end
else
    aviso "SDDM: no elegido, se deja el inicio de sesión de KDE."
end
