# =====================================================================
#  09 · Cierre: colores del fondo, esquema de KDE y arranque de Tatsu
# =====================================================================

# --- Colores desde el fondo actual (matugen) y esquema Ryu en KDE ---
info "Colores: tomando los colores del fondo actual"
rm -f ~/.local/state/tatsu/sync-fondo-last
bash $TATSU/sistema/sync-fondo/ryu-sync-fondo.sh >> $LOG 2>&1
if test -s ~/.config/tatsu/colors.json
    ok "Colores de Tatsu creados desde tu fondo"
else if bash $TATSU/sistema/sync-fondo/ryu-matugen.sh $TATSU/assets/gaming/gaming.png vibrant 0 >> $LOG 2>&1; and test -s ~/.config/tatsu/colors.json
    ok "Colores iniciales de Tatsu creados (cambian al elegir un fondo con Super+Ctrl+W)"
else
    aviso "No se pudieron sacar los colores del fondo; Tatsu usará su paleta de respaldo hasta que elijas un fondo"
end
if test -f ~/.local/share/color-schemes/Ryu.colors
    plasma-apply-colorscheme Ryu >/dev/null 2>&1
    and ok "Esquema de color Ryu aplicado a KDE"
end

# --- Arrancar Tatsu ahora (al iniciar sesión arranca sola) ---
if pgrep -f "qs -p $TATSU" >/dev/null
    ok "Tatsu ya está en marcha"
else
    env MALLOC_CONF=thp:never,narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0 qs -p $TATSU -d >/dev/null 2>&1
    sleep 3
    if pgrep -f "qs -p $TATSU" >/dev/null
        ok "Tatsu arrancó"
    else
        fallo "Tatsu no arrancó; mira el registro con: qs log -p ~/Tatsu"
    end
end

# --- Lo que solo puede hacer el usuario ---
manual "Fondos: copia tus imágenes y videos en tu carpeta Imágenes y agrégalos con el botón + del selector (Super+Ctrl+W)."
manual "Íconos (opcional): Preferencias del sistema → Colores y temas → Íconos → Obtener nuevos (por ejemplo Kora o Papirus)."
manual "Google Calendar (opcional): abre el calendario de la barra y pega tu dirección iCal secreta (Google Calendar → Configuración → Integrar el calendario)."
manual "Clima: elige tu ciudad en Ajustes de Tatsu (Super+Ctrl+S) → Tiempo."
manual "Atajos: Super+K muestra todos los atajos de Tatsu."
