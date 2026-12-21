#!/bin/sh
# Tatsu · borde de la ventana activa (generado por matugen)
kwriteconfig6 --file kwinrc --group Round-Corners --key ActiveOutlineUsePalette false
kwriteconfig6 --file kwinrc --group Round-Corners --key ActiveOutlineUseCustom true
kwriteconfig6 --file kwinrc --group Round-Corners --key OutlineColor '{{colors.primary.default.hex}}'
qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect kwin4_effect_shapecorners
