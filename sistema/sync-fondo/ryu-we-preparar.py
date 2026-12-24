#!/usr/bin/env python3
# ============================================================
#  Tatsu · deja Waywallen listo para animar la pantalla de bloqueo
#  1) De fábrica detiene la animación al bloquear: se cambia a
#     "pausar", que en la pantalla de bloqueo no tiene efecto.
#  2) El bloqueo recuerda su propio fondo: se borra para que use el
#     mismo del escritorio.
#  Waywallen guarda sus ajustes al cerrarse, así que solo si hay algo
#  que cambiar se cierra antes (ryu-we-aplicar.sh lo vuelve a abrir).
# ============================================================
import os
import pathlib
import re
import subprocess
import time


def ajustar(texto):
    linea = 'session_locked = "pause"'
    salida, seccion = [], ""
    for l in texto.splitlines():
        s = l.strip()
        if s.startswith("["):
            seccion = s.strip("[]").replace('"', "").replace("'", "")
        elif seccion.startswith("display.kde-lock-") and re.match(r"last_wallpaper\s*=", s):
            continue
        elif seccion == "global.auto_replay" and re.match(r"session_locked\s*=", s):
            continue
        salida.append(l)
    cabeza = "[global.auto_replay]"
    if cabeza in salida:
        salida.insert(salida.index(cabeza) + 1, linea)
    else:
        salida += ["", cabeza, linea]
    return "\n".join(salida).lstrip("\n") + "\n"


def corriendo():
    return subprocess.run(["pgrep", "-x", "waywallen"], capture_output=True).returncode == 0


def main():
    base = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
    ruta = pathlib.Path(base, "waywallen", "config.toml")
    texto = ruta.read_text() if ruta.exists() else ""
    if texto and sorted(ajustar(texto).split()) == sorted(texto.split()):
        return
    if corriendo():
        subprocess.run(["pkill", "-x", "waywallen"])
        for _ in range(50):
            if not corriendo():
                break
            time.sleep(0.1)
        texto = ruta.read_text() if ruta.exists() else ""
    ruta.parent.mkdir(parents=True, exist_ok=True)
    ruta.write_text(ajustar(texto))


if __name__ == "__main__":
    main()
