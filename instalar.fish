#!/usr/bin/env fish
# =====================================================================
#  TATSU · INSTALADOR
#  Uso:  fish ~/Tatsu/instalar.fish           (todo, en orden)
#        fish ~/Tatsu/instalar.fish 04 05     (solo esos módulos)
#  Primero hace TODAS las preguntas; después trabaja sin interrumpir.
#  Módulos: ~/Tatsu/instalador/NN-nombre.fish
# =====================================================================

set -g TATSU $HOME/Tatsu
set -g MODS $TATSU/instalador
set -g LOG $HOME/.cache/tatsu/instalador.log
set -g FALLOS
set -g MANUAL

# ---------------------------- avisos ---------------------------------
function info
    set_color cyan; echo ":: $argv"; set_color normal
    echo ":: $argv" >> $LOG
end
function ok
    set_color green; echo "  ✔ $argv"; set_color normal
    echo "  OK $argv" >> $LOG
end
function aviso
    set_color yellow; echo "  ! $argv"; set_color normal
    echo "  !  $argv" >> $LOG
end
function fallo
    set_color red; echo "  ✘ $argv"; set_color normal
    echo "  XX $argv" >> $LOG
    set -ga FALLOS "$argv"
end
function manual
    set -ga MANUAL "$argv"
end
function pregunta
    # pregunta "texto" [s|n]  → el segundo valor es la respuesta por defecto
    set -l def n
    test (count $argv) -ge 2; and set def $argv[2]
    set -l marca "[s/N]"
    test $def = s; and set marca "[S/n]"
    read -l -P "  ? $argv[1] $marca " r
    test -z "$r"; and set r $def
    string match -qi -r '^(s|si|sí|y|yes)$' -- $r
end
function tiene_paquete
    pacman -Qq $argv[1] >/dev/null 2>&1
end

function quiere
    # quiere VARIABLE "pregunta": usa lo respondido al inicio o, en modo suelto, pregunta ahora
    test "$$argv[1]" = si; and return 0
    test "$SUELTO" -gt 0; and pregunta $argv[2] n
end

set -g ELEGIDO_SDDM
set -g ELEGIDO_FONDO
set -g ELEGIDO_GRUB
source $MODS/disenos.fish

mkdir -p (dirname $LOG)
echo "===== Tatsu · instalador · "(date '+%F %T')" =====" >> $LOG

# ------------------------ comprobaciones -----------------------------
info "Tatsu · comprobando el equipo"

if test (id -u) -eq 0
    fallo "No lo ejecutes como root ni con sudo. Usa tu usuario normal."
    exit 1
end
if test (uname -m) != x86_64
    fallo "Tatsu solo funciona en equipos de 64 bits (x86_64)."
    exit 1
end
if not grep -qiE '^(ID|ID_LIKE)=.*(arch|cachyos)' /etc/os-release
    fallo "Tatsu solo funciona en CachyOS o Arch Linux."
    exit 1
end
if not test -f $TATSU/shell.qml
    fallo "No encuentro Tatsu en ~/Tatsu. Clona el repositorio ahí primero."
    exit 1
end
if not command -q plasmashell
    fallo "No encuentro KDE Plasma. Instala CachyOS con KDE primero."
    exit 1
end
if not string match -qi '*KDE*' -- "$XDG_CURRENT_DESKTOP"
    fallo "Ejecuta el instalador desde una sesión de KDE Plasma (no desde una consola de texto)."
    exit 1
end
if not curl -sfI --max-time 10 https://archlinux.org >/dev/null
    fallo "Sin conexión a internet. Conéctate y vuelve a intentarlo."
    exit 1
end
ok "CachyOS/Arch de 64 bits, sesión de KDE, internet y Tatsu en ~/Tatsu"

# --------------------------- preguntas -------------------------------
# Si se piden módulos sueltos (fish instalar.fish 04), no se pregunta lo opcional.
set -g OPC_GRUB no
set -g OPC_SDDM no
set -g OPC_HERONITE no
set -g OPC_MANGORYU no
set -g OPC_VATIOS no
set -g OPC_WE no
set -g OPC_SPOTIFY no
set -g OPC_HIBERNAR no
set -g OPC_TV no
set -g SUELTO (count $argv)

if test (count $argv) -eq 0
    echo
    info "Preguntas (después el instalador trabaja solo)"
    echo "  Steam, Heroic y Chromium se instalan siempre. Lo siguiente es opcional:"
    echo

    pregunta "¿Instalar Heronite (lanzador de juegos; será el lanzador por defecto)?" n; and set OPC_HERONITE si
    pregunta "¿Instalar MangoRyu (medidor de FPS y temperaturas dentro de los juegos)?" n; and set OPC_MANGORYU si
    if test $OPC_MANGORYU = si
        echo "    Los vatios de la CPU necesitan permiso de lectura de un contador que es solo de root"
        echo "    (riesgo PLATYPUS, visto solo en laboratorio). No lo uses en PCs compartidos."
        pregunta "¿Mostrar los vatios de la CPU en MangoRyu?" s; and set OPC_VATIOS si
    end
    pregunta "¿Preparar fondos de Wallpaper Engine (Waywallen; Wallpaper Engine se compra en Steam)?" n; and set OPC_WE si
    pregunta "¿Instalar Spotify y conectarlo al reproductor de la barra?" n; and set OPC_SPOTIFY si
    pregunta "¿Activar Hibernar (crea un archivo de intercambio del tamaño de tu RAM; te guía paso a paso)?" n; and set OPC_HIBERNAR si
    pregunta "¿Tu PC se congela al conectar un segundo monitor o TV?" n; and set OPC_TV si

    # Diseños con vista previa (Esc en el de GRUB vuelve al de SDDM)
    set -l paso sddm
    while test $paso != listo
        set -l despues grub
        test -f /etc/default/grub; or set despues listo
        switch $paso
            case sddm
                elegir_sddm; or exit 1
                set -g ELEGIDO_FONDO no
                switch $ELEGIDO_SDDM
                    case 'ryu-*'
                        set paso fondo
                    case '*'
                        set paso $despues
                end
            case fondo
                elegir_fondo --volver
                switch $status
                    case 0
                        set paso $despues
                    case 10
                        set paso sddm
                    case '*'
                        exit 1
                end
            case grub
                elegir_grub --volver
                switch $status
                    case 0
                        set paso listo
                    case 10
                        set paso sddm
                    case '*'
                        exit 1
                end
        end
    end
    test "$ELEGIDO_SDDM" != no; and set OPC_SDDM si
    if not test -f /etc/default/grub
        aviso "Este equipo no usa GRUB: se salta el tema de arranque."
    else if test "$ELEGIDO_GRUB" != no
        set OPC_GRUB si
    end

    echo
    info "Resumen de lo elegido"
    echo "  GRUB: $ELEGIDO_GRUB · SDDM: $ELEGIDO_SDDM"
    string match -q 'ryu-*' -- $ELEGIDO_SDDM; and echo "  Fondo de SDDM: $ELEGIDO_FONDO"
    echo "  Heronite: $OPC_HERONITE · MangoRyu: $OPC_MANGORYU · Vatios CPU: $OPC_VATIOS"
    echo "  Wallpaper Engine: $OPC_WE · Spotify: $OPC_SPOTIFY · Hibernar: $OPC_HIBERNAR · Arreglo de TV: $OPC_TV"
    echo
    if not pregunta "¿Empezar la instalación?" s
        aviso "Instalación cancelada. No se cambió nada."
        exit 0
    end
end

# -------------------- permisos de administrador ----------------------
info "Pidiendo la contraseña de administrador (una sola vez)"
if not sudo -v
    fallo "Sin permisos de administrador no se puede seguir."
    exit 1
end
# Mantiene vivo el permiso mientras dura la instalación
fish -c 'while true; sudo -n -v 2>/dev/null; sleep 50; end' &
set -g SUDO_PID $last_pid

# --------------------------- módulos ---------------------------------
if not test -d $MODS
    fallo "No existe la carpeta $MODS"
    kill $SUDO_PID 2>/dev/null
    exit 1
end

for m in $MODS/*.fish
    set -l nombre (basename $m .fish)
    string match -qr "^[0-9][0-9]-" -- $nombre; or continue
    set -l num (string sub -l 2 $nombre)
    if test (count $argv) -gt 0; and not contains -- $num $argv
        continue
    end
    echo
    info "Módulo $nombre"
    source $m
end

kill $SUDO_PID 2>/dev/null

# ----------------------------- resumen -------------------------------
echo
info "Resumen"
if test (count $FALLOS) -gt 0
    set_color red
    echo "  Hubo problemas en:"
    for f in $FALLOS
        echo "   - $f"
    end
    set_color normal
else
    ok "Todo se instaló sin fallos"
end
if test (count $MANUAL) -gt 0
    set_color yellow
    echo "  Te toca hacer a mano:"
    for p in $MANUAL
        echo "   - $p"
    end
    set_color normal
end
echo
echo "  Registro completo: $LOG"
if test $SUELTO -eq 0
    aviso "Falta reiniciar para terminar (GRUB, inicio de sesión, atajos, cursor y apps Flatpak)."
    if pregunta "¿Reiniciar ahora? Guarda antes lo que tengas abierto." s
        systemctl reboot
    end
else
    aviso "Cierra sesión y vuelve a entrar para terminar (atajos, KWin y cursor)."
end
