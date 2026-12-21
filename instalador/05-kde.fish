# =====================================================================
#  05 · KDE y KWin
#  Escritorios, foco, efectos, Krohnkite, bordes redondeados, scripts
#  de KWin de Tatsu, cursor, panel de KDE y arreglo opcional del TV.
# =====================================================================

function kw
    # kw ARCHIVO GRUPO CLAVE VALOR
    kwriteconfig6 --file $argv[1] --group $argv[2] --key $argv[3] $argv[4]
end

# --- Complementos de terceros incluidos en el repo (sin internet) ---
mkdir -p ~/.local/share/kwin/effects ~/.local/share/kwin/scripts ~/.local/share/plasma/wallpapers
for e in $TATSU/terceros/kwin-effects/kwin6_effect_*
    rm -rf ~/.local/share/kwin/effects/(basename $e)
    cp -r $e ~/.local/share/kwin/effects/
end
rm -rf ~/.local/share/kwin/scripts/krohnkite
cp -r $TATSU/terceros/kwin-scripts/krohnkite ~/.local/share/kwin/scripts/
rm -rf ~/.local/share/plasma/wallpapers/luisbocanegra.smart.video.wallpaper.reborn
cp -r $TATSU/terceros/plasma-wallpapers/luisbocanegra.smart.video.wallpaper.reborn ~/.local/share/plasma/wallpapers/
ok "Krohnkite, efectos Burn-My-Windows y fondos de video instalados"

# --- Scripts de KWin propios (enlaces al repo) ---
for s in ryu-bridge ryu-restore
    rm -rf ~/.local/share/kwin/scripts/$s
    ln -sfn $TATSU/kwin/$s ~/.local/share/kwin/scripts/$s
end
ok "Scripts de KWin ryu-bridge y ryu-restore enlazados"

# --- Escritorios: 10 en 2 filas, independientes por pantalla ---
kw kwinrc Desktops Number 10
kw kwinrc Desktops Rows 2
kw kwinrc Windows PerOutputVirtualDesktops true

# --- Foco y bordes de pantalla ---
kw kwinrc Windows FocusPolicy FocusFollowsMouse
kw kwinrc Windows NextFocusPrefersMouse true
kw kwinrc Windows DelayFocusInterval 0
kw kwinrc EdgeBarrier EdgeBarrier 0
kw kwinrc Effect-overview BorderActivate 9

# --- Efectos y animaciones (tarea 3.5) ---
kw kwinrc Plugins blurEnabled true
kw kwinrc Effect-blur BlurStrength 8
kw kwinrc Effect-blur NoiseStrength 0
kw kwinrc Plugins kwin6_effect_hexagonEnabled true
kw kwinrc Plugins scaleEnabled false
kw kwinrc Plugins fadeEnabled false
kw kwinrc Plugins glideEnabled false
kw kwinrc Plugins squashEnabled false
kw kwinrc Plugins magiclampEnabled true
kw kwinrc Plugins slideEnabled true
kw kwinrc Plugins fadedesktopEnabled false
kw kdeglobals KDE AnimationDurationFactor 1.5

# --- Scripts y efectos activos ---
kw kwinrc Plugins krohnkiteEnabled true
kw kwinrc Plugins minimizeallEnabled true
kw kwinrc Plugins ryu-bridgeEnabled true
kw kwinrc Plugins ryu-restoreEnabled true
kw kwinrc Plugins kwin4_effect_shapecornersEnabled true

# --- Bordes redondeados (Rounded Corners) ---
kw kwinrc Round-Corners Size 12
kw kwinrc Round-Corners InactiveCornerRadius 12
kw kwinrc Round-Corners SecondOutlineThickness 0
kw kwinrc Round-Corners InactiveSecondOutlineThickness 0
kw kwinrc Round-Corners DisableOutlineTile false
kw kwinrc Round-Corners DisableRoundTile false

# --- Krohnkite: copia todas las claves de kde/krohnkite.conf ---
for linea in (grep '=' $TATSU/kde/krohnkite.conf)
    set -l kv (string split -m1 '=' -- $linea)
    kw kwinrc Script-krohnkite $kv[1] $kv[2]
end
ok "KWin: escritorios, foco, efectos, Krohnkite y bordes configurados"

# --- Aviso de volumen de KDE apagado (Tatsu tiene el suyo) ---
kw plasmarc OSD Enabled false

# --- Cursor Ryuden-Colmillo, tamaño 64 ---
kw kcminputrc Mouse cursorSize 64
plasma-apply-cursortheme Ryuden-Colmillo >/dev/null 2>&1
kw kcminputrc Mouse cursorTheme Ryuden-Colmillo
ok "Cursor Ryuden-Colmillo activo (se ve completo al volver a entrar)"

# --- Skin del Monitor del sistema: cara «Ryu Anillo» ---
mkdir -p ~/.local/share/ksysguard/sensorfaces
rm -rf ~/.local/share/ksysguard/sensorfaces/org.ryu.ring
cp -r $TATSU/sistema/monitor-sistema/org.ryu.ring ~/.local/share/ksysguard/sensorfaces/
ok "Cara «Ryu Anillo» para el Monitor del sistema instalada"

# --- Quitar el panel de KDE (Tatsu tiene su barra; el escritorio y el fondo se quedan) ---
if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript 'panels().forEach(function (p) { p.remove(); })' >/dev/null 2>&1
    ok "Panel de KDE quitado"
else
    aviso "No se pudo quitar el panel de KDE ahora; quítalo después con clic derecho → Quitar panel"
end

# --- Arreglo opcional: congelamiento al conectar un segundo monitor o TV ---
if quiere OPC_TV "¿Tu PC se congela al conectar un segundo monitor o TV?"
    mkdir -p ~/.config/environment.d
    echo "KWIN_FORCE_SW_CURSOR=1" > ~/.config/environment.d/kwin-ra24.conf
    ok "Arreglo del TV aplicado (KWIN_FORCE_SW_CURSOR=1)"
end

# --- Aplicar en KWin sin cerrar sesión ---
qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
ok "KWin recargado"
