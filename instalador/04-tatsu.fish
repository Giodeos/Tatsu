# =====================================================================
#  04 · Archivos de Tatsu en su lugar
#  Scripts, fuentes, cursor, matugen, kitty, fish, GTK, autostart,
#  servicio de sincronización de colores y batería del mouse.
#  Lo que ya exista se guarda antes como <archivo>.antes-tatsu
# =====================================================================

function respaldar
    # Guarda una copia del archivo existente (una sola vez)
    if test -e $argv[1]; and not test -L $argv[1]; and not test -e $argv[1].antes-tatsu
        cp -a $argv[1] $argv[1].antes-tatsu
    end
end

# --- Scripts en ~/.local/bin (enlaces: se actualizan con git pull) ---
mkdir -p ~/.local/bin
for s in ryu-keybinds ryu-keyedit ryu-ocr ryu-repeat ryu-kde-open ryu-navegador
    chmod +x $TATSU/scripts/$s
    ln -sfn $TATSU/scripts/$s ~/.local/bin/$s
end
chmod +x $TATSU/sistema/sync-fondo/*.sh $TATSU/sistema/gaming/*.sh $TATSU/sistema/rounded-corners/ryu-corners-rebuild 2>/dev/null
ok "Scripts de Tatsu en ~/.local/bin"

# --- Fuentes propias ---
mkdir -p ~/.local/share/fonts/tatsu
cp -f $TATSU/assets/fonts/*.ttf ~/.local/share/fonts/tatsu/
fc-cache -f >/dev/null 2>&1
ok "Fuentes de Tatsu instaladas"

# --- Cursor Ryuden-Colmillo ---
mkdir -p ~/.icons
rm -rf ~/.icons/Ryuden-Colmillo
cp -r $TATSU/sistema/cursor/Ryuden-Colmillo ~/.icons/
ok "Cursor Ryuden-Colmillo copiado"

# --- Foto de usuario: el logo de Tatsu si todavía no hay una ---
set -l foto (fish $TATSU/sistema/avatar/ryu-avatar.fish 2>>$LOG)
and ok "$foto"
or aviso "No se pudo poner el logo como foto de usuario; puedes elegir una en Preferencias del sistema → Usuarios"

# --- Carpetas de datos de Tatsu ---
mkdir -p ~/.config/tatsu ~/.local/state/tatsu ~/.cache/tatsu
cp -f $TATSU/assets/gaming/gaming.png ~/.config/tatsu/gaming.png
ok "Imagen del Modo Gaming en ~/.config/tatsu"

# --- matugen: configuración y plantillas ---
mkdir -p ~/.config/matugen/templates
respaldar ~/.config/matugen/config.toml
cp -f $TATSU/theme/plantillas/config.toml ~/.config/matugen/config.toml
for t in ryu.colors ryu-alt.colors ryu-kitty.conf ryu-borde.sh ryu-gtk.css
    cp -f $TATSU/theme/plantillas/$t ~/.config/matugen/templates/$t
end
ok "matugen configurado (sin post_hook en ryu-kde)"

# --- kitty ---
mkdir -p ~/.config/kitty
respaldar ~/.config/kitty/kitty.conf
respaldar ~/.config/kitty/custom.conf
cp -f $TATSU/sistema/kitty/kitty.conf ~/.config/kitty/kitty.conf
cp -f $TATSU/sistema/kitty/custom.conf ~/.config/kitty/custom.conf
test -e ~/.config/kitty/colors-matugen.conf; or touch ~/.config/kitty/colors-matugen.conf
ok "kitty configurado (transparencia 0.5, colores de matugen)"

# --- fish: funciones y saludo con ryufetch ---
mkdir -p ~/.config/fish/functions
for f in ryu ryufetch tv-on tv-off tv-toggle __tatsu_pantallas
    set -l origen $TATSU/sistema/fish/$f.fish
    test $f = ryufetch; and set origen $TATSU/sistema/fastfetch/ryufetch.fish
    ln -sfn $origen ~/.config/fish/functions/$f.fish
end
touch ~/.config/fish/config.fish
if not grep -q 'ryufetch' ~/.config/fish/config.fish
    respaldar ~/.config/fish/config.fish
    begin
        echo
        echo "# Tatsu · saludo con fastfetch e imagen al azar"
        cat $TATSU/sistema/fish/tatsu-saludo.fish
    end >> ~/.config/fish/config.fish
end
mkdir -p ~/.config/fastfetch
respaldar ~/.config/fastfetch/config.jsonc
cp -f $TATSU/sistema/fastfetch/config.jsonc ~/.config/fastfetch/config.jsonc
cp -f $TATSU/assets/logo/ryu-logo.png ~/.config/fastfetch/logo.png
ok "fish: funciones ryu, ryufetch, tv-* y saludo"

# --- GTK: colores de matugen en apps GTK ---
for v in gtk-3.0 gtk-4.0
    mkdir -p ~/.config/$v
    touch ~/.config/$v/gtk.css
    touch ~/.config/$v/ryu-colors.css
    if not grep -q "ryu-colors.css" ~/.config/$v/gtk.css
        echo "@import 'ryu-colors.css';" >> ~/.config/$v/gtk.css
    end
end
ok "GTK: colores de Tatsu en apps GTK"

# --- Inicio automático de Tatsu ---
mkdir -p ~/.config/autostart
sed "s|^Exec=.*|Exec=env MALLOC_CONF=thp:never,narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0 qs -p $TATSU|" $TATSU/sistema/autostart/tatsu.desktop > ~/.config/autostart/tatsu.desktop
ok "Tatsu arrancará solo al iniciar sesión"

# --- Servicio de colores al cambiar el fondo (ryu-sync-fondo) ---
mkdir -p ~/.config/systemd/user
cp -f $TATSU/sistema/sync-fondo/ryu-sync-fondo.service $TATSU/sistema/sync-fondo/ryu-sync-fondo.path ~/.config/systemd/user/
systemctl --user daemon-reload
if systemctl --user enable --now ryu-sync-fondo.path >/dev/null 2>&1
    ok "Servicio ryu-sync-fondo activo"
else
    fallo "No se pudo activar el servicio ryu-sync-fondo"
end

# --- Batería del mouse ATTACK SHARK (regla udev de solo lectura) ---
sudo install -Dm644 $TATSU/sistema/mouse-battery/70-ryu-mouse-battery.rules /etc/udev/rules.d/70-ryu-mouse-battery.rules
sudo udevadm control --reload-rules
sudo udevadm trigger --subsystem-match=hidraw
ok "Regla de la batería del mouse instalada"
