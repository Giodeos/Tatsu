# =====================================================================
#  07 · Extras opcionales: Heronite, MangoRyu, Wallpaper Engine, Spotify
#  Cada uno solo si se eligió al principio (o se pregunta en modo suelto).
# =====================================================================

# Último archivo publicado en GitHub cuyo nombre cumple un patrón
function ultimo_github
    # ultimo_github dueño/repo patrón  → imprime la URL de descarga
    curl -fsSL https://api.github.com/repos/$argv[1]/releases/latest \
        | jq -r --arg p $argv[2] '.assets[] | select(.name | test($p)) | .browser_download_url' \
        | head -1
end

manual "Steam y Heroic: inicia sesión en tus tiendas (el instalador no maneja cuentas)."

# --------------------------- Heronite ----------------------------------
if quiere OPC_HERONITE "¿Instalar Heronite (lanzador de juegos)?"
    set -l tmp (mktemp -d)
    set -l url (ultimo_github RafaelGoulartB/Heronite 'x86_64\\.pkg\\.tar\\.zst$')
    set -l sums (ultimo_github RafaelGoulartB/Heronite '^SHA256SUMS$')
    if test -z "$url"
        fallo "Heronite: no encontré el paquete en GitHub"
    else
        set -l nombre (basename $url)
        curl -fsSL -o $tmp/$nombre $url
        and curl -fsSL -o $tmp/SHA256SUMS $sums
        if test $status -eq 0; and grep " $nombre\$" $tmp/SHA256SUMS | sed "s|  |  $tmp/|" | sha256sum -c --quiet - 2>/dev/null
            if sudo pacman -U --needed --noconfirm $tmp/$nombre
                ok "Heronite instalado ($nombre)"
                # Lanzador por defecto; Tatsu lo confirma la primera vez que se usa el Modo Gaming
                if not test -e ~/.local/state/tatsu/gaming.json
                    mkdir -p ~/.local/state/tatsu
                    echo '{"launcher":"heronite","asked":false,"waitMinutes":10,"controllers":{}}' > ~/.local/state/tatsu/gaming.json
                end
                manual "Heronite: en Ajustes activa «Mantener en la bandeja al cerrar» e inicia sesión en tus tiendas."
            else
                fallo "Heronite: pacman no pudo instalar $nombre"
            end
        else
            fallo "Heronite: la descarga no se pudo verificar (SHA256SUMS); no se instaló"
        end
    end
    rm -rf $tmp
end

# --------------------------- MangoRyu ----------------------------------
if quiere OPC_MANGORYU "¿Instalar MangoRyu (FPS y temperaturas dentro de los juegos)?"
    set -l src ~/.local/src/MangoRyu
    if test -d $src/.git
        git -C $src pull --ff-only
    else
        mkdir -p (dirname $src)
        git clone https://github.com/Giodeos/MangoRyu $src
    end
    if test -x $src/mangoryu/install.sh; or test -f $src/mangoryu/install.sh
        sudo pacman -S --needed --noconfirm git meson ninja glslang python-mako vulkan-headers libglvnd libx11 libxkbcommon wayland wayland-protocols dbus nlohmann-json spdlog libdrm cmake pkgconf gcc
        if begin; cd $src; and bash mangoryu/install.sh; end
            ok "MangoRyu instalado (~/.local/bin/mangoryu)"
        else
            fallo "MangoRyu: falló mangoryu/install.sh"
        end
        cd $TATSU
    else
        fallo "MangoRyu: no encontré mangoryu/install.sh en el repositorio"
    end
    sudo pacman -S --needed --noconfirm mangohud >/dev/null
    mkdir -p ~/.config/MangoHud
    ln -sfn $TATSU/sistema/gaming/MangoHud.conf ~/.config/MangoHud/MangoHud.conf
    sed "s|/home/giodeos|$HOME|g" $TATSU/sistema/gaming/mangoryu.conf > ~/.config/MangoHud/mangoryu.conf
    ok "MangoHud y MangoRyu configurados (Pause abre/cierra, F11 cambia de esquina)"
    python3 $TATSU/scripts/ryu-mangoryu-steam --una-vez
    ok "MangoRyu en Steam: Tatsu lo pone solo en cada juego, con Steam cerrado"
    manual "MangoRyu en Heroic: en Ajustes del juego > Avanzado > Envoltorio pon  $HOME/.local/bin/mangoryu"
    # Vatios de la CPU: ya se aceptó al inicio; en modo suelto pregunta el propio script
    set -l vatios $src/mangoryu/habilitar-vatios-cpu.sh
    if test -f $vatios
        set -l listo 1
        if test "$OPC_VATIOS" = si
            echo s | bash $vatios >/dev/null; and set listo 0
        else if test "$SUELTO" -gt 0
            bash $vatios; and set listo 0
        end
        if test $listo -eq 0
            ok "Vatios de la CPU revisados (se aplican también en cada arranque)"
        else if test "$OPC_VATIOS" = si
            fallo "MangoRyu: no se pudo habilitar la lectura de los vatios de la CPU"
        end
    end
end

# ------------------------ Wallpaper Engine -----------------------------
if quiere OPC_WE "¿Preparar fondos de Wallpaper Engine (Waywallen)?"
    if paru -S --needed --noconfirm --skipreview waywallen-bin waywallen-display plasma-wallpaper-waywallen
        sudo chmod -R go+rX /opt/waywallen-bin
        ok "Waywallen instalado desde el AUR"
    else
        fallo "Wallpaper Engine: paru no pudo instalar Waywallen"
    end
    set -l url (ultimo_github waywallen/open-wallpaper-engine '^open-wallpaper-engine-.*-linux-x86_64\\.zip$')
    set -l dest ~/.local/share/waywallen/plugins/org.waywallen.open-wallpaper-engine
    if test -n "$url"; and curl -fsSL -o /tmp/tatsu-owe.zip $url
        rm -rf $dest
        mkdir -p $dest
        if unzip -q -o /tmp/tatsu-owe.zip -d $dest
            chmod +x $dest/bin/* 2>/dev/null
            ok "Plugin Open Wallpaper Engine instalado ("(basename $url)")"
        else
            fallo "Wallpaper Engine: no se pudo descomprimir el plugin"
        end
        rm -f /tmp/tatsu-owe.zip
    else
        fallo "Wallpaper Engine: no se pudo descargar el plugin Open Wallpaper Engine"
    end
    manual "Wallpaper Engine: en Steam inicia sesión, activa Steam Play e instala Wallpaper Engine (es de pago). Tus fondos del Workshop se bajan solos y Tatsu los detecta en el filtro WE."
end

# ----------------------------- Spotify ---------------------------------
if quiere OPC_SPOTIFY "¿Instalar Spotify y conectarlo al reproductor de la barra?"
    if sudo flatpak install -y --noninteractive flathub com.spotify.Client
        ok "Spotify instalado (Flatpak)"
    else
        fallo "Spotify: flatpak no pudo instalarlo"
    end
    # Regla de ventana «Spotify Minimizado» (abre sin ventana; el reproductor de Tatsu lo controla)
    if not test -f ~/.config/kwinrulesrc
        cp $TATSU/kde/kwinrulesrc ~/.config/kwinrulesrc
    else if not grep -q 'com.spotify.Client' ~/.config/kwinrulesrc
        set -l id c76144be-9e74-4466-97b7-bc8a65be51a1
        set -l orden (kreadconfig6 --file kwinrulesrc --group General --key Order)
        if test -n "$orden"
            kwriteconfig6 --file kwinrulesrc --group General --key Order "$orden,$id"
        else
            kwriteconfig6 --file kwinrulesrc --group General --key Order $id
        end
        for k in "Description=Spotify Minimizado" "minimize=true" "minimizerule=3" "wmclass=com.spotify.Client" "wmclassmatch=1"
            set -l kv (string split -m1 '=' -- $k)
            kwriteconfig6 --file kwinrulesrc --group $id --key $kv[1] $kv[2]
        end
    end
    qdbus6 org.kde.KWin /KWin reconfigure >/dev/null 2>&1
    ok "Regla de ventana «Spotify Minimizado» creada"
end
