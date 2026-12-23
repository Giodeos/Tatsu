#!/usr/bin/env python3
# ============================================================
#  Tatsu · registra en Waywallen las bibliotecas de Steam
#  Waywallen solo aplica fondos que estén en su biblioteca, y la
#  carpeta de Steam se agrega a mano en su ventana. Esto hace lo
#  mismo por su canal interno (WebSocket local) y luego le pide que
#  lea los fondos. Se puede repetir: lo ya registrado se deja igual.
#  Uso: ryu-we-registrar.py CARPETA_WORKSHOP...
#       (las que imprime ryu-we-buscar.sh)
# ============================================================
import base64
import os
import re
import socket
import struct
import subprocess
import sys

BUS = ["org.waywallen.waywallen.Daemon", "/org/waywallen/waywallen/Daemon",
       "org.waywallen.waywallen.Daemon1"]
PLUGIN = "wallpaper_engine"      # nombre interno de Open Wallpaper Engine
FINAL = "/steamapps/workshop/content/431960"


def busctl(orden, *args, espera=10):
    r = subprocess.run(["busctl", "--user", f"--timeout={espera}", orden, *BUS, *args],
                       capture_output=True, text=True)
    if r.returncode != 0:
        raise RuntimeError(r.stderr.strip())
    return r.stdout.strip()


# --- protobuf (proto/control.proto de Waywallen): solo lo necesario ---
def varint(n):
    out = b""
    while True:
        n, b = n >> 7, n & 0x7F
        if not n:
            return out + bytes([b])
        out += bytes([b | 0x80])


def campo(num, datos):
    return varint(num << 3 | 2) + varint(len(datos)) + datos


def pedir_biblioteca(num, ruta):
    # Request { request_id = 1; library_add = 27 { path = 1; plugin_name = 2 } }
    return b"\x08" + varint(num) + campo(27, campo(1, ruta.encode()) + campo(2, PLUGIN.encode()))


# --- WebSocket mínimo ---
def recibir(s, n):
    datos = b""
    while len(datos) < n:
        parte = s.recv(n - len(datos))
        if not parte:
            raise OSError("Waywallen cerró la conexión")
        datos += parte
    return datos


def conectar(puerto):
    s = socket.create_connection(("127.0.0.1", puerto), 5)
    clave = base64.b64encode(os.urandom(16)).decode()
    s.sendall((f"GET / HTTP/1.1\r\nHost: 127.0.0.1:{puerto}\r\nUpgrade: websocket\r\n"
               f"Connection: Upgrade\r\nSec-WebSocket-Key: {clave}\r\n"
               "Sec-WebSocket-Version: 13\r\n\r\n").encode())
    cabecera = b""
    while b"\r\n\r\n" not in cabecera:
        cabecera += recibir(s, 1)
    if b" 101 " not in cabecera.split(b"\r\n")[0]:
        raise OSError("Waywallen no aceptó la conexión")
    return s


def enviar(s, datos):
    n = len(datos)
    largo = bytes([0x80 | n]) if n < 126 else b"\xfe" + struct.pack(">H", n)
    mascara = os.urandom(4)
    s.sendall(b"\x82" + largo + mascara + bytes(b ^ mascara[i % 4] for i, b in enumerate(datos)))


def leer(s):
    tipo, n = recibir(s, 2)
    n &= 0x7F
    if n == 126:
        n = struct.unpack(">H", recibir(s, 2))[0]
    elif n == 127:
        n = struct.unpack(">Q", recibir(s, 8))[0]
    return tipo & 0x0F, recibir(s, n)


def esperar(s, num):
    # ServerFrame { response = 1 { request_id = 1 ... } }; los avisos (event = 2) se saltan.
    # Devuelve "" si salió bien, o el error
    marca = b"\x08" + varint(num)
    while True:
        tipo, datos = leer(s)
        if tipo == 8:
            raise OSError("Waywallen cerró la conexión")
        if tipo == 2 and datos[:1] == b"\x0a":
            i = 1
            while datos[i] & 0x80:
                i += 1
            respuesta = datos[i + 1:]
            if respuesta.startswith(marca):
                # status = 2: 1 es OK. Si ya estaba registrada contesta error, y está bien
                bien = respuesta[len(marca):len(marca) + 2] == b"\x10\x01"
                if bien or b"already registered" in respuesta:
                    return ""
                return re.sub(rb"[^\x20-\x7e]+", b" ", respuesta).decode().strip()


def main():
    raices = [r[:-len(FINAL)] for r in sys.argv[1:] if r.endswith(FINAL)]
    if not raices:
        return 1
    puerto = int(re.search(r"\d+", busctl("get-property", "WsPort").split()[-1]).group())
    fallo = 0
    with conectar(puerto) as s:
        s.settimeout(15)
        for num, raiz in enumerate(raices, 1):
            enviar(s, pedir_biblioteca(num, raiz))
            error = esperar(s, num)
            if error:
                print(f"{raiz}: {error}", file=sys.stderr)
                fallo = 1
        s.sendall(b"\x88\x80" + os.urandom(4))      # cierre normal
    print("fondos leídos:", busctl("call", "Rescan", espera=120).split()[-1])
    return fallo


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, RuntimeError, ValueError) as e:
        print("No se pudo registrar Steam en Waywallen:", e, file=sys.stderr)
        sys.exit(1)
