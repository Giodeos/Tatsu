# =====================================================================
#  03 · Paquetes de los repos (CachyOS / Arch)
#  Todo lo que la shell necesita, más Steam, Heroic y Chromium.
#  Nada se compila: todo viene ya construido de los repos.
# =====================================================================

set -l base \
    quickshell matugen libvips ffmpeg qt6-multimedia qt6-multimedia-ffmpeg \
    jq imagemagick tesseract tesseract-data-spa playerctl qt6-tools \
    python python-evdev wl-clipboard spectacle kitty fastfetch fish \
    lm_sensors libnotify xdg-user-dirs power-profiles-daemon fzf git curl unzip \
    pipewire wireplumber networkmanager kcalc dolphin chromium flatpak paru \
    inter-font ttf-jetbrains-mono-nerd ttf-nerd-fonts-symbols \
    kwin-effect-rounded-corners

set -l juegos steam heroic-games-launcher

# --- Controlador de video de 32 bits para Steam (según la tarjeta) ---
set -l gpu (lspci 2>/dev/null | grep -iE 'vga|3d|display')
set -l lib32
if string match -qi '*nvidia*' -- $gpu
    set lib32 lib32-nvidia-utils
else if string match -qi -r 'amd|ati|radeon' -- $gpu
    set lib32 lib32-vulkan-radeon lib32-mesa
else if string match -qi '*intel*' -- $gpu
    set lib32 lib32-vulkan-intel lib32-mesa
end

if not grep -q '^\[multilib\]' /etc/pacman.conf
    aviso "El repositorio multilib está apagado: Steam no se podrá instalar."
    set juegos heroic-games-launcher
    set lib32
end

# --- Instalación ---
info "Actualizando el sistema e instalando paquetes (puede tardar varios minutos)"
if sudo pacman -Syu --needed --noconfirm $base
    ok "Paquetes de la shell instalados"
else
    fallo "Paquetes: falló la instalación de los paquetes base (mira el mensaje de pacman arriba)"
end

if test (count $lib32) -gt 0
    if sudo pacman -S --needed --noconfirm $lib32
        ok "Controlador de video de 32 bits: $lib32"
    else
        fallo "Paquetes: no se instaló el controlador de 32 bits ($lib32)"
    end
end

if sudo pacman -S --needed --noconfirm $juegos
    ok "Instalados: $juegos"
else
    fallo "Paquetes: no se instalaron $juegos"
end

# --- Flathub (para apps Flatpak, como Spotify si se elige) ---
if command -q flatpak
    sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo 2>/dev/null
end

fc-cache -f >/dev/null 2>&1
