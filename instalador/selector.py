#!/usr/bin/env python3
"""Tatsu · elegir un diseño viendo la vista previa dentro de la terminal.

  selector.py --titulo T --salida ARCHIVO [--volver] "clave|etiqueta|imagen" ...

Escribe la clave elegida en ARCHIVO. Sale con 10 si se pidió volver (Esc).
"""
import argparse
import hashlib
import os
import select
import shutil
import subprocess
import sys
import termios
import tty


TECLAS = {"[A": "arriba", "OA": "arriba", "[B": "abajo", "OB": "abajo", "[5~": "repag",
          "[6~": "avpag", "[H": "inicio", "OH": "inicio", "[F": "fin", "OF": "fin"}


def hay_tecla(fd, espera=0.0):
    return bool(select.select([fd], [], [], espera)[0])


def tecla(fd):
    c = os.read(fd, 1)
    if c == b"\x1b":                      # flechas, rueda del mouse o Esc solo
        if not hay_tecla(fd, 0.05):
            return "esc"
        sec = os.read(fd, 1).decode(errors="ignore")
        while hay_tecla(fd, 0.05):        # hasta el final de ESTA tecla; las demás quedan en cola
            f = os.read(fd, 1).decode(errors="ignore")
            sec += f
            if f.isalpha() or f == "~":
                break
        return TECLAS.get(sec, "")
    if c in (b"\r", b"\n"):
        return "enter"
    return c.decode(errors="ignore")


VIDEOS = (".mp4", ".webm", ".mkv", ".mov", ".avi")


def captura(video):
    """Un fotograma del video, guardado para no repetirlo. None si no se puede."""
    d = os.path.expanduser("~/.cache/tatsu/vistas")
    nombre = hashlib.md5(f"{video}{os.path.getmtime(video)}".encode()).hexdigest()
    jpg = os.path.join(d, nombre + ".jpg")
    if not os.path.isfile(jpg) and shutil.which("ffmpeg"):
        os.makedirs(d, exist_ok=True)
        for segundo in ("1", "0"):          # los videos muy cortos no llegan al segundo 1
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-ss", segundo, "-i", video,
                            "-frames:v", "1", "-vf", "scale=1280:-2", jpg],
                           stdin=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if os.path.isfile(jpg):
                break
    return jpg if os.path.isfile(jpg) else None


def dibujar(a, ops, i):
    cols, filas = shutil.get_terminal_size((100, 40))
    # --lista-larga: más nombres a la vista y la imagen más pequeña
    lista = min(len(ops), max(6, int(filas * 0.38)) if a.lista_larga else 6)
    alto = max(8, filas - lista - 7)
    # ?2026: la terminal muestra el cuadro completo de una vez; ?25l: sin cursor
    print("\033[?2026h\033[?25l\033[2J\033[H", end="")
    print(f"\033[1;36m:: {a.titulo}\033[0m\n", flush=True)
    img = ops[i][2]
    if img.lower().endswith(VIDEOS) and os.path.isfile(img):
        print("  (video: captura)")
        img = captura(img) or img
        alto -= 1
    if img and os.path.isfile(img) and shutil.which("chafa"):
        subprocess.run(["chafa", f"--size={cols - 2}x{alto}", "--animate=off", img])
    elif img and not img.startswith("-"):
        print(f"  (vista previa: {img})")
    else:
        print("  (sin vista previa: se deja como está)")
    print()
    ini = max(0, min(i - lista // 2, len(ops) - lista))
    for k in range(ini, ini + lista):
        marca = "\033[1;32m▶ " if k == i else "  "
        num = (k + 1) % len(ops)          # la última es la 0 (dejar como está)
        print(f"{marca}{num}) {ops[k][1]}\033[0m")
    volver = "   Esc volver" if a.volver else ""
    saltar = "   RePág/AvPág saltar 10" if len(ops) > 10 else ""
    print(f"\n\033[2m↑ ↓ o rueda cambiar la vista{saltar}   Enter elegir{volver}   ({i + 1} de {len(ops)})"
          "\033[0m\033[?25l\033[?2026l", end="", flush=True)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--titulo", required=True)
    p.add_argument("--salida", required=True)
    p.add_argument("--volver", action="store_true")
    p.add_argument("--lista-larga", action="store_true")
    p.add_argument("opciones", nargs="+")
    a = p.parse_args()
    ops = [(o.split("|") + ["", ""])[:3] for o in a.opciones]
    fd = sys.stdin.fileno()
    antes = termios.tcgetattr(fd)
    i = 0
    # Pantalla aparte: al salir queda la terminal como estaba y la rueda envía flechas
    print("\033[?1049h", end="", flush=True)
    try:
        tty.setcbreak(fd, termios.TCSANOW)     # sin descartar teclas pulsadas mientras dibuja
        while True:
            if not hay_tecla(fd):              # si quedan pulsaciones, se procesan antes de dibujar
                dibujar(a, ops, i)
                tty.setcbreak(fd, termios.TCSANOW)
            t = tecla(fd)
            if t in ("arriba", "k"):
                i = (i - 1) % len(ops)
            elif t in ("abajo", "j"):
                i = (i + 1) % len(ops)
            elif t == "repag":
                i = max(0, i - 10)
            elif t == "avpag":
                i = min(len(ops) - 1, i + 10)
            elif t == "inicio":
                i = 0
            elif t == "fin":
                i = len(ops) - 1
            elif t.isdigit() and int(t) < len(ops) <= 10:
                i = (int(t) - 1) % len(ops)
            elif t == "esc" and a.volver:
                return 10
            elif t == "enter":
                with open(a.salida, "w") as f:
                    f.write(ops[i][0])
                return 0
    except KeyboardInterrupt:
        return 130
    finally:
        print("\033[?2026l\033[?25h\033[?1049l", end="", flush=True)
        termios.tcsetattr(fd, termios.TCSADRAIN, antes)


if __name__ == "__main__":
    sys.exit(main())
