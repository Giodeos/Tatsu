#!/usr/bin/env python3
# ============================================================
#  Tatsu · Modo Gaming (4.21b): lee el control
#  Escribe una línea por pulsación:
#  arriba, abajo, izquierda, derecha, a, b
#  Solo se ejecuta mientras hay una pregunta en pantalla.
# ============================================================
import glob
import os
import select
import struct
import time

PATRON = "/dev/input/js*"
BOTONES = {0: "a", 1: "b"}
EJES = {0: ("izquierda", "derecha"), 1: ("arriba", "abajo"),   # palanca
        6: ("izquierda", "derecha"), 7: ("arriba", "abajo")}   # cruceta

abiertos = {}   # ruta -> descriptor
activos = {}    # (ruta, eje) -> dirección pulsada
ultimo = {}     # orden -> momento (evita repetidas)


def avisar(orden):
    ahora = time.monotonic()
    if ahora - ultimo.get(orden, 0) > 0.12:
        print(orden, flush=True)
    ultimo[orden] = ahora


def procesar(ruta, datos):
    _, valor, tipo, numero = struct.unpack("IhBB", datos)
    if tipo == 1 and valor == 1 and numero in BOTONES:
        avisar(BOTONES[numero])
    elif tipo == 2 and numero in EJES:
        menos, mas = EJES[numero]
        direccion = menos if valor < -20000 else mas if valor > 20000 else None
        if direccion and activos.get((ruta, numero)) != direccion:
            avisar(direccion)
        if direccion or abs(valor) < 10000:
            activos[(ruta, numero)] = direccion


while True:
    for ruta in glob.glob(PATRON):
        if ruta not in abiertos:
            try:
                abiertos[ruta] = os.open(ruta, os.O_RDONLY | os.O_NONBLOCK)
            except OSError:
                pass
    if not abiertos:
        time.sleep(0.5)
        continue
    listos, _, _ = select.select(list(abiertos.values()), [], [], 0.5)
    for ruta, fd in list(abiertos.items()):
        if fd not in listos:
            continue
        try:
            datos = os.read(fd, 8)
            if len(datos) != 8:
                raise OSError
            procesar(ruta, datos)
        except BlockingIOError:
            pass
        except OSError:
            os.close(fd)
            del abiertos[ruta]
