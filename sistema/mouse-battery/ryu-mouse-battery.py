#!/usr/bin/env python3
"""
Tatsu · Lector de batería del mouse ATTACK SHARK X3 (dongle 1d57:fa60)

Solo ESCUCHA: nunca le envía nada al mouse (las escrituras HID a ciegas
lo desconfiguraron una vez). El dongle manda cada ~2 s, por su interfaz
del fabricante (in02), el reporte:

    03 VV 40 ST NN
       |     |  +-- nivel: con VV=10 (X3) va de 0 a 10 (pasos de 10 %)
       |     |                con VV=E5 va de 0 a 100 (%)
       |     +----- estado: 01 = en batería, 03 = cargando
       +----------- variante del firmware

Las tramas "03 VV 01 00 00" son cortes del enlace y se ignoran.
Con el cable USB-C conectado el mouse pasa a modo cableado (1d57:fa61)
y el dongle se calla: eso se informa como "charging".

Salida (una línea, solo cuando algo cambia):
    level <0-100> <0|1>   nivel y si está cargando
    charging              cable conectado (dongle callado)
    asleep                mouse apagado o dormido
    absent                no hay dongle
    noperm                falta la regla udev (70-ryu-mouse-battery.rules)
"""

import glob
import os
import select
import time

DONGLE = "usb:v1D57pFA60"
WIRED = "usb:v1D57pFA61"
ASLEEP_AFTER = 10      # segundos sin tramas → dormido

_last = None


def say(msg):
    global _last
    if msg != _last:
        print(msg, flush=True)
        _last = msg


def find(prefix, suffix=""):
    """Busca el hidraw por modalias (el número hidrawN cambia al reconectar)."""
    for node in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        try:
            with open(os.path.join(node, "device/../modalias")) as f:
                ma = f.read().strip()
        except OSError:
            continue
        if ma.startswith(prefix) and ma.endswith(suffix):
            return "/dev/" + os.path.basename(node)
    return None


def parse(data):
    """Devuelve (nivel 0..100, cargando) o None si no es trama de batería."""
    if len(data) < 5 or data[0] != 0x03 or data[2] != 0x40:
        return None
    raw = data[4]
    level = raw * 10 if data[1] == 0x10 else raw
    if level > 100:
        return None
    return level, data[3] == 0x03


def listen(path):
    try:
        fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
    except PermissionError:
        say("noperm")
        time.sleep(5)
        return
    except OSError:
        time.sleep(3)
        return

    last_frame = time.time()
    try:
        while os.path.exists(path):
            ready, _, _ = select.select([fd], [], [], 2)
            if ready:
                try:
                    data = os.read(fd, 64)
                except BlockingIOError:
                    data = b""
                except OSError:
                    return
                frame = parse(data)
                if frame:
                    last_frame = time.time()
                    say(f"level {frame[0]} {int(frame[1])}")
                    continue
            if find(WIRED):
                say("charging")
                return
            if time.time() - last_frame > ASLEEP_AFTER:
                say("asleep")
    finally:
        os.close(fd)


def main():
    while True:
        if find(WIRED):
            say("charging")
            time.sleep(2)
            continue
        path = find(DONGLE, "in02")
        if path is None:
            say("absent")
            time.sleep(3)
            continue
        listen(path)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass