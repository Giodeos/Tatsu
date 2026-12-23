#!/usr/bin/env fish
# Tatsu · instalador de SDDM (inicio de sesión)
# Temas basados en sddm-astronaut-theme de Keyitdev (GPL-3.0-or-later).
# Uso: fish instalar-sddm.fish

set aqui (dirname (realpath (status filename)))
set fondos_dir (xdg-user-dir PICTURES 2>/dev/null; or echo $HOME/Imágenes)

echo "== Tatsu · SDDM =="

# 1. Dependencias
echo "-- Instalando dependencias..."
sudo pacman -S --needed --noconfirm sddm qt6-svg qt6-virtualkeyboard qt6-multimedia-ffmpeg qt6-5compat ffmpeg matugen jq 2>&1
or begin
    echo "Falló la instalación de paquetes. Revisa el error de arriba."
    exit 1
end

# 2. Copiar los dos estilos
for t in ryu-panel ryu-centro
    if not test -d $aqui/$t
        echo "No encuentro $aqui/$t"
        exit 1
    end
    sudo rm -rf /usr/share/sddm/themes/$t
    sudo cp -r $aqui/$t /usr/share/sddm/themes/$t
    sudo mkdir -p /usr/share/sddm/themes/$t/Backgrounds
    if test -d /usr/share/sddm/themes/$t/Fonts
        sudo mkdir -p /usr/share/fonts/sddm-astronaut
        sudo cp -r /usr/share/sddm/themes/$t/Fonts/. /usr/share/fonts/sddm-astronaut/
    end
    sudo sed -i 's/^BypassSystemButtonsChecks=.*/BypassSystemButtonsChecks="false"/' /usr/share/sddm/themes/$t/Themes/astronaut.conf
end
sudo fc-cache -f

# 3. Elegir estilo (el instalador ya lo trae elegido en TATSU_SDDM_ESTILO)
set estilo $TATSU_SDDM_ESTILO
if string match -q 'qylock:*' -- "$estilo"
    set tema (string replace 'qylock:' '' -- $estilo)
    set origen $TATSU_QYLOCK/themes/$tema
    set estilo qylock-(string replace -a / - -- $tema)
    if test -f $origen/Main.qml
        sudo pacman -S --needed --noconfirm qt6-declarative qt6-multimedia gst-plugins-base gst-plugins-good gst-plugins-bad gst-plugins-ugly
        sudo rm -rf /usr/share/sddm/themes/$estilo
        sudo cp -r $origen /usr/share/sddm/themes/$estilo
        or exit 1
    else
        echo "No se encontró el tema de qylock; se usa Panel lateral."
        set estilo ryu-panel
    end
else if test -z "$estilo"
    echo
    echo "Elige el estilo:"
    echo "  1) Panel lateral (ryu-panel)"
    echo "  2) Centrado (ryu-centro)"
    read -P "Número: " opcion
    switch $opcion
        case 2
            set estilo ryu-centro
        case '*'
            set estilo ryu-panel
    end
end
echo "Estilo: $estilo"

# 4. Elegir fondo
set lista
if test -d $fondos_dir
    set lista (find $fondos_dir -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' \) | sort)
end

set fondo ""
echo
if string match -q 'qylock-*' -- $estilo
    set fondo "SIN CAMBIAR EL FONDO"
else if test "$TATSU_SDDM_FONDO" = no
    set fondo "SIN CAMBIAR EL FONDO"
else if test -n "$TATSU_SDDM_FONDO"
    set fondo $TATSU_SDDM_FONDO
else if test (count $lista) -gt 0
    if command -q fzf
        set fondo (printf '%s\n' $lista "OTRO ARCHIVO MIO" "SIN CAMBIAR EL FONDO" | fzf --prompt="Fondo para SDDM > ")
    else
        echo "Fondos disponibles:"
        set i 1
        for f in $lista
            echo "  $i) "(basename $f)
            set i (math $i + 1)
        end
        set otro (math (count $lista) + 1)
        set nada (math (count $lista) + 2)
        echo "  $otro) Otro archivo mío"
        echo "  $nada) No cambiar el fondo"
        read -P "Número: " n
        if test "$n" = "$otro"
            set fondo "OTRO ARCHIVO MIO"
        else if test "$n" = "$nada"
            set fondo "SIN CAMBIAR EL FONDO"
        else if test -n "$lista[$n]"
            set fondo $lista[$n]
        end
    end
else
    echo "No hay carpeta de fondos todavía ($fondos_dir)."
    set fondo "OTRO ARCHIVO MIO"
end

if test "$fondo" = "OTRO ARCHIVO MIO"
    read -P "Ruta completa de tu imagen o video: " fondo
end

if test -n "$fondo"; and test "$fondo" != "SIN CAMBIAR EL FONDO"
    if test -f "$fondo"
        sudo fish $aqui/ryu-sddm-fondo.fish $estilo "$fondo" 2>&1
    else
        echo "No existe el archivo: $fondo (se deja el fondo como está)"
    end
end

# 5. Configurar SDDM con el tema elegido
sudo mkdir -p /etc/sddm.conf.d
printf '[Theme]\nCurrent=%s\n' $estilo | sudo tee /etc/sddm.conf.d/ryu.conf >/dev/null
echo "Tema configurado: $estilo"

# 6. Activar SDDM (opcional)
echo
if set -q TATSU_SDDM_ACTIVAR
    set r s
else
    read -P "¿Activar SDDM ahora y desactivar Plasma Login Manager? (s/N) " r
end
if test "$r" = s -o "$r" = S
    sudo systemctl disable plasmalogin.service 2>&1
    sudo systemctl enable --force sddm.service 2>&1
    echo "Listo. SDDM arrancará en el próximo reinicio."
else
    echo "No se cambió nada. Para activarlo luego: fish instalar-sddm.fish"
end

# 7. Avisos
echo
echo "Base de los estilos: sddm-astronaut-theme de Keyitdev (GPL-3.0-or-later)."
