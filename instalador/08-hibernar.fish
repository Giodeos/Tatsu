# =====================================================================
#  08 · Hibernar (opcional)
#  1) Si el sistema ya puede hibernar, no toca nada.
#  2) Si ya hay una partición o un archivo de intercambio en disco del
#     tamaño de la RAM, lo usa. Si no, crea un archivo (btrfs o ext4).
#  3) Lo deja en fstab con prioridad baja (zram se sigue usando primero)
#     y pone resume= y resume_offset= en GRUB.
#  El botón Hibernar de la rueda de apagado llama a systemctl hibernate.
#  SIN PROBAR hasta la reinstalación definitiva.
# =====================================================================

function puede_hibernar
    busctl call org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager CanHibernate 2>/dev/null
end

if quiere OPC_HIBERNAR "¿Activar Hibernar (archivo de intercambio del tamaño de tu RAM)?"
    set -l ram_kb (awk '/MemTotal/ {print $2}' /proc/meminfo)
    set -l ram_b (math "$ram_kb * 1024")
    set -l gib (math --scale=0 "ceil($ram_kb / 1048576)")

    info "Hibernar · paso 1 de 5: revisar lo que ya existe"
    if string match -q '*"yes"*' -- (puede_hibernar)
        ok "Hibernar ya está activo (lo dejó listo la instalación); no se cambia nada"
        manual "Hibernar: pruébalo desde la rueda de apagado (Super+X) o con Super+Shift+X."
    else
        # ¿Hay intercambio en disco (no zram) de al menos el 90 % de la RAM?
        set -l existente ""
        set -l tipo ""
        for l in (swapon --show=NAME,TYPE,SIZE --bytes --noheadings)
            set -l c (string split -n ' ' -- $l)
            string match -q '/dev/zram*' -- $c[1]; and continue
            if test $c[3] -ge (math --scale=0 "$ram_b * 0.9")
                set existente $c[1]
                set tipo $c[2]
                break
            end
        end

        set -l bien 1
        set -l resume_uuid ""
        set -l offset ""
        set -l archivo ""
        set -l creado 0

        if test "$tipo" = partition
            ok "Ya existe una partición de intercambio suficiente: $existente (se usa esa)"
            set resume_uuid (sudo blkid -s UUID -o value $existente)
        else
            if test "$tipo" = file
                set archivo $existente
                ok "Ya existe un archivo de intercambio suficiente: $archivo (se usa ese)"
            else
                set -l fs (findmnt -no FSTYPE /)
                set -l libre_gib (math --scale=0 (df --output=avail -k / | tail -1 | string trim)" / 1048576")
                echo "  RAM: $gib GiB · sistema de archivos: $fs · espacio libre: $libre_gib GiB"
                if not contains -- "$fs" btrfs ext4
                    fallo "Hibernar: el disco usa $fs; solo se automatiza en btrfs o ext4"
                    set bien 0
                else if test $libre_gib -lt (math $gib + 10)
                    fallo "Hibernar: falta espacio (se necesitan "(math $gib + 10)" GiB libres)"
                    set bien 0
                else
                    set archivo /swap/swapfile
                    test "$fs" = ext4; and set archivo /swapfile
                    info "Hibernar · paso 2 de 5: crear un archivo de intercambio de $gib GiB en $archivo"
                    if test "$fs" = btrfs
                        test -d /swap; or sudo btrfs subvolume create /swap >/dev/null
                        and sudo btrfs filesystem mkswapfile --size {$gib}g --uuid clear $archivo >/dev/null
                        and sudo swapon --priority 0 $archivo
                        or set bien 0
                    else
                        sudo fallocate -l {$gib}G $archivo
                        and sudo chmod 600 $archivo
                        and sudo mkswap $archivo >/dev/null
                        and sudo swapon --priority 0 $archivo
                        or set bien 0
                    end
                    if test $bien -eq 1
                        set creado 1
                        ok "Archivo de intercambio creado y activo"
                    else
                        fallo "Hibernar: no se pudo crear el archivo de intercambio"
                    end
                end
            end

            if test $bien -eq 1
                set resume_uuid (findmnt -no UUID -T $archivo)
                if test (findmnt -no FSTYPE -T $archivo) = btrfs
                    set offset (sudo btrfs inspect-internal map-swapfile -r $archivo)
                else
                    set offset (sudo filefrag -v $archivo | awk '$1=="0:" {sub(/\.\./,"",$4); print $4}')
                end
            end
        end

        if test $bien -eq 1
            info "Hibernar · paso 3 de 5: activarlo en cada arranque (fstab)"
            if test $creado -eq 1; and not grep -q "^$archivo " /etc/fstab
                sudo cp -n /etc/fstab /etc/fstab.antes-hibernar
                echo "$archivo none swap defaults,pri=0 0 0" | sudo tee -a /etc/fstab >/dev/null
                ok "Agregado a fstab (copia en /etc/fstab.antes-hibernar)"
            else
                ok "fstab no necesita cambios"
            end

            info "Hibernar · paso 4 de 5: decirle al arranque dónde está el intercambio"
            if test -f /etc/default/grub
                sudo cp -n /etc/default/grub /etc/default/grub.antes-hibernar
                if sudo python3 -I -c '
import re, sys
p = "/etc/default/grub"
u, o = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "")
s = open(p).read()
def f(m):
    q = m.group(1)
    t = [x for x in m.group(2).split() if not x.startswith(("resume=", "resume_offset="))]
    t.append("resume=UUID=" + u)
    if o:
        t.append("resume_offset=" + o)
    return "GRUB_CMDLINE_LINUX_DEFAULT=" + q + " ".join(t) + q
s2, n = re.subn(r"^GRUB_CMDLINE_LINUX_DEFAULT=([\x27\"])(.*?)\1", f, s, flags=re.M)
assert n == 1
open(p, "w").write(s2)
' $resume_uuid $offset
                    and sudo grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1
                    ok "GRUB actualizado (copia en /etc/default/grub.antes-hibernar)"
                else
                    fallo "Hibernar: no se pudo actualizar GRUB (quedó la copia /etc/default/grub.antes-hibernar)"
                end
            else
                aviso "Este equipo no usa GRUB: con el arranque systemd de CachyOS suele bastar; si no hiberna, agrega a mano resume=UUID=$resume_uuid $offset"
            end

            # Arranque inicial sin systemd: necesita el gancho resume
            if not grep -qE '^HOOKS=.*\bsystemd\b' /etc/mkinitcpio.conf; and not grep -qE '^HOOKS=.*\bresume\b' /etc/mkinitcpio.conf
                sudo sed -i '/^HOOKS=/ s/filesystems/filesystems resume/' /etc/mkinitcpio.conf
                and sudo mkinitcpio -P >/dev/null 2>&1
                and ok "Gancho resume agregado al arranque inicial"
            end

            info "Hibernar · paso 5 de 5: comprobar"
            set -l puede (puede_hibernar)
            if string match -q '*"yes"*' -- "$puede"
                ok "El sistema ya puede hibernar"
            else
                aviso "El sistema todavía no confirma Hibernar ($puede); suele quedar listo al reiniciar"
            end
            manual "Hibernar: reinicia y pruébalo desde la rueda de apagado (Super+X) o con Super+Shift+X."
        end
    end
end
