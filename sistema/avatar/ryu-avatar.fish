#!/usr/bin/env fish
# Tatsu · foto de usuario inicial (el logo de Tatsu)
# La usan el inicio de sesión (SDDM) y el bloqueo de KDE. Si el usuario ya
# tiene una foto, no se toca (salvo con --cambiar). Para cambiarla: Preferencias del sistema → Usuarios.

set -l logo (realpath (dirname (status filename))/../../assets/logo/avatar.png)
set -l cuenta org.freedesktop.Accounts /org/freedesktop/Accounts/User(id -u) org.freedesktop.Accounts.User

set -l actual (busctl get-property $cuenta IconFile 2>/dev/null | string replace -r '^s "(.*)"$' '$1')
if not contains -- --cambiar $argv
    if test -n "$actual" -a -s "$actual"; or test -s ~/.face.icon
        echo "Ya tienes una foto de usuario; se deja como está."
        exit 0
    end
end

if busctl call $cuenta SetIconFile s $logo >/dev/null
    echo "Logo de Tatsu puesto como foto de usuario."
else
    echo "No se pudo poner la foto de usuario."
    exit 1
end
