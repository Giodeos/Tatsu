#!/usr/bin/env python3
"""Tatsu · herramienta de temas de GRUB (tarea 4.33).

Temas: Ryu_Grub_01 = Ryū (dragón). Los siguientes: 02 Nagare, 03 Shima, 04 Arcade, 05 Obsidiana.

Uso (desde cualquier carpeta):
  python3 ~/Tatsu/grub/ryu_grub.py armar Ryu_Grub_01   -> genera el tema
  python3 ~/Tatsu/grub/ryu_grub.py ver Ryu_Grub_01     -> lo abre en QEMU
  python3 ~/Tatsu/grub/ryu_grub.py todo Ryu_Grub_01    -> armar + ver

No toca el arranque real: solo escribe en ~/Tatsu/grub/themes/<tema>
y usa /tmp para la vista previa.
"""
import math
import os
import shutil
import struct
import subprocess
import sys
import unicodedata
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

BASE = Path(__file__).resolve().parent
THEMES = BASE / "themes"
ORIGEN = THEMES / "ryu-actual"
# Dónde se escribe el tema armado. El instalador usa una carpeta aparte (TATSU_GRUB_SALIDA)
# para no modificar los archivos del repositorio.
SALIDA = Path(os.environ.get("TATSU_GRUB_SALIDA") or THEMES)
IMAGENES = BASE / "imagenes"                     # imágenes de los temas, incluidas en el repositorio
ORIGINALES = {                                   # archivo en el repo -> original (para "ryu_grub.py imagenes")
    "ryu.jpg": "Dragón Cachy05.png",
    "nagare.jpg": "Ryucach.png",
    "shima.jpg": "Dragón Cachy.png",
    "obsidiana.png": "Dragón Cachy5.png",
}
W, H = 2560, 1440
CYAN = (34, 211, 238)
VIOLETA = (199, 125, 255)
IMAGEN_DRAGON = IMAGENES / "ryu.jpg"
# Paleta del diseño A (tomada de la imagen Dragón Cachy05)
A_TITULO = (53, 214, 255)
A_TARJETA = (4, 16, 30, 205)


def pct(px, total):
    """GRUB solo entiende porcentajes enteros: se escribe como N%-M (resta en px)."""
    p = px * 100 // total
    if p * total == px * 100:
        return f"{p}%"
    resto = round((p + 1) * total / 100 - px)
    return f"{p + 1}%-{resto}" if resto else f"{p + 1}%"


def pf2_nombre(ruta):
    d = Path(ruta).read_bytes()
    i = 12
    while i + 8 <= len(d):
        tag = d[i:i + 4]
        n = struct.unpack(">I", d[i + 4:i + 8])[0]
        if tag == b"NAME":
            return d[i + 8:i + 8 + n].split(b"\0")[0].decode()
        if tag == b"DATA":
            break
        i += 8 + n
    raise RuntimeError(f"No encontré el nombre dentro de {ruta}")


def pf2_entero(ruta, etiqueta):
    """Lee un valor numérico (p. ej. ASCE = ascenso) de la cabecera de una .pf2."""
    d = Path(ruta).read_bytes()
    i = 12
    while i + 8 <= len(d):
        tag = d[i:i + 4]
        n = struct.unpack(">I", d[i + 4:i + 8])[0]
        if tag == etiqueta and n == 2:
            return struct.unpack(">H", d[i + 8:i + 10])[0]
        if tag == b"DATA":
            break
        i += 8 + n
    return None


def tope_centrado(ttf, pf2, tam, cy):
    """Valor de 'top' para que la altura de las mayúsculas quede centrada en cy.
    GRUB dibuja la línea base en top + ascenso de la fuente."""
    f = ImageFont.truetype(ttf, tam)
    alto_mayus = -f.getbbox("H", anchor="ls")[1]
    asc = pf2_entero(pf2, b"ASCE") or f.getmetrics()[0]
    return round(cy - asc + alto_mayus / 2)


def buscar_fuente(familia):
    # Primero las fuentes del repositorio: el GRUB se instala antes que las fuentes del sistema
    propia = BASE.parent / "assets/fonts" / (familia.replace(" ", "") + ".ttf")
    if propia.exists():
        return str(propia)
    salida = subprocess.run(
        ["fc-match", "-f", "%{family}|%{file}", familia],
        capture_output=True, text=True, check=True).stdout
    fam, _, ruta = salida.partition("|")
    if familia.lower() not in fam.lower():
        print(f"  aviso: no hay '{familia}', se usa '{fam.split(',')[0]}'")
    return ruta


def crear_fuente(familia, tam, destino, etiqueta, negrita=False):
    ruta = buscar_fuente(familia)
    out = destino / f"{etiqueta}-{tam}.pf2"
    cmd = ["grub-mkfont", "-s", str(tam), "-o", str(out)] + (["-b"] if negrita else []) + [ruta]
    subprocess.run(cmd, check=True, capture_output=True)
    return pf2_nombre(out), ruta


def tarjeta_vidrio(fondo, caja, radio=28, relleno=(9, 13, 38, 208), borde=CYAN + (150,)):
    x0, y0, x1, y1 = caja
    reg = fondo.crop(caja).filter(ImageFilter.GaussianBlur(26)).convert("RGBA")
    reg = Image.alpha_composite(reg, Image.new("RGBA", reg.size, relleno))
    ImageDraw.Draw(reg, "RGBA").rounded_rectangle(
        (0, 0, reg.width - 1, reg.height - 1), radio,
        outline=borde, width=2)
    mascara = Image.new("L", reg.size, 0)
    ImageDraw.Draw(mascara).rounded_rectangle(
        (0, 0, reg.width - 1, reg.height - 1), radio, fill=255)
    fondo.paste(reg.convert("RGB"), (x0, y0), mascara)


def barra_seleccion(destino, alto, color, radio):
    base = Image.new("RGBA", (alto * 3, alto), (0, 0, 0, 0))
    ImageDraw.Draw(base).rounded_rectangle(
        (0, 0, alto * 3 - 1, alto - 1), radio, fill=color + (255,))
    base.crop((0, 0, alto // 2, alto)).save(destino / "select_w.png")
    base.crop((alto * 3 - alto // 2, 0, alto * 3, alto)).save(destino / "select_e.png")
    base.crop((alto, 0, alto + 8, alto)).save(destino / "select_c.png")


def preparar_carpeta(nombre):
    if not (ORIGEN / "background.png").exists():
        sys.exit(f"Falta {ORIGEN}/background.png (el tema ryu-actual).")
    d = SALIDA / nombre
    d.mkdir(parents=True, exist_ok=True)
    shutil.copytree(ORIGEN / "icons", d / "icons", dirs_exist_ok=True)
    shutil.copy(ORIGEN / "terminus-18.pf2", d / "terminus-18.pf2")
    return d


def armar_ryu_01(imagen=None, titulo="RyuOS", items=5):
    # --- Medidas (en px sobre 2560x1440). Para mover todo: CAJA_Y0 ---
    CAJA_X0, CAJA_X1 = 330, 1290
    CAJA_Y0 = 320
    ALTO_ITEM, ESPACIO, N_ITEMS = 64, 10, 5
    MENU_X, MENU_ANCHO = 360, 900
    MENU_Y = CAJA_Y0 + 104
    MENU_FIN = MENU_Y + N_ITEMS * ALTO_ITEM + (N_ITEMS - 1) * ESPACIO
    PISTA_Y = MENU_FIN + 64            # separación entre el menú y "Enter: iniciar..."
    CAJA_Y1 = PISTA_Y + 28 + 32
    CUENTA_Y = CAJA_Y0 + 36            # cuenta regresiva: arriba a la derecha

    d = preparar_carpeta("Ryu_Grub_01")
    fuente_item, ttf = crear_fuente("Space Grotesk", 28, d, "fuente")
    fuente_pista, _ = crear_fuente("Space Grotesk", 22, d, "fuente")

    origen = Path(imagen) if imagen else IMAGEN_DRAGON
    if not origen.exists():
        sys.exit(f"No encuentro la imagen: {origen}")
    fondo = Image.open(origen).convert("RGB").resize((W, H), Image.LANCZOS)
    tarjeta_vidrio(fondo, (CAJA_X0, CAJA_Y0, CAJA_X1, CAJA_Y1), relleno=A_TARJETA,
                   borde=A_TITULO + (190,))
    dib = ImageDraw.Draw(fondo)
    try:
        dib.text((MENU_X + 12, CAJA_Y0 + 22), titulo,
                 font=ImageFont.truetype(ttf, 44), fill=A_TITULO)
    except OSError:
        print("  aviso: no pude dibujar el título con la fuente")
    fondo.save(d / "background.png")

    barra_seleccion(d, ALTO_ITEM, A_TITULO, 18)
    alto_menu = MENU_FIN - MENU_Y + 40

    (d / "theme.txt").write_text(f'''# Ryu_Grub_01 · Ryū (dragón renovado). Generado por ryu_grub.py
title-text: ""
desktop-image: "background.png"
desktop-color: "#04101e"
terminal-font: "Terminus Regular 18"
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"

+ boot_menu {{
  left = {pct(MENU_X, W)}
  top = {pct(MENU_Y, H)}
  width = {pct(MENU_ANCHO, W)}
  height = {pct(alto_menu, H)}
  item_font = "{fuente_item}"
  item_color = "#e6f4ff"
  selected_item_color = "#0a1220"
  icon_width = 40
  icon_height = 40
  item_icon_space = 22
  item_height = {ALTO_ITEM}
  item_padding = 16
  item_spacing = {ESPACIO}
  selected_item_pixmap_style = "select_*.png"
}}

+ label {{
  left = {pct(CAJA_X0, W)}
  top = {pct(PISTA_Y, H)}
  width = {pct(CAJA_X1 - CAJA_X0, W)}
  align = "center"
  color = "#8fb3c9"
  font = "{fuente_pista}"
  text = "Enter: iniciar   E: editar   C: consola"
}}

+ label {{
  id = "__timeout__"
  left = {pct(CAJA_X0, W)}
  top = {pct(CUENTA_Y, H)}
  width = {pct(CAJA_X1 - CAJA_X0 - 42, W)}
  align = "right"
  color = "#35d6ff"
  font = "{fuente_pista}"
  text = "Inicio automático en %d s"
}}
''')
    print("Tema Ryu_Grub_01 listo en", d)


IMAGEN_NAGARE = IMAGENES / "nagare.jpg"
N_PLATA = (222, 236, 255)


def barra_contorno(destino, alto, color, radio):
    """Selección de Nagare: relleno suave + línea fina (usa transparencia del PNG)."""
    base = Image.new("RGBA", (alto * 3, alto), (0, 0, 0, 0))
    ImageDraw.Draw(base).rounded_rectangle(
        (0, 0, alto * 3 - 1, alto - 1), radio, fill=color + (85,),
        outline=color + (255,), width=2)
    base.crop((0, 0, alto // 2, alto)).save(destino / "select_w.png")
    base.crop((alto * 3 - alto // 2, 0, alto * 3, alto)).save(destino / "select_e.png")
    base.crop((alto, 0, alto + 8, alto)).save(destino / "select_c.png")


def sombra_suave(fondo, caja, desenfoque=80, alpha=200):
    """Oscurece con borde difuminado (sin recuadro) para que el texto se lea."""
    capa = Image.new("L", fondo.size, 0)
    ImageDraw.Draw(capa).rectangle(caja, fill=alpha)
    capa = capa.filter(ImageFilter.GaussianBlur(desenfoque))
    fondo.paste((2, 6, 16), mask=capa)


NOMBRE_COLOR = (199, 125, 255)      # violeta Ryu: contrasta con el blanco de la nariz


def armar_ryu_02(imagen=None, titulo="RyuOS", items=5):
    # --- Medidas (px sobre 2560x1440). Todo cuelga de estas cuatro ---
    TITULO_Y = 585                       # entre los dos colmillos grandes
    PISTA_Y = 716                        # a nivel de la punta de los colmillos
    MENU_Y = PISTA_Y + 84
    ALTO_ITEM, ESPACIO, N_ITEMS = 72, 10, 5
    MENU_X, MENU_ANCHO = 800, 960        # centrado en 1280
    MENU_FIN = MENU_Y + N_ITEMS * ALTO_ITEM + (N_ITEMS - 1) * ESPACIO
    CUENTA_Y = MENU_FIN + 26
    CENTRO_ROSTRO = 1315                 # el eje del dragón está ~35 px a la derecha del centro

    d = preparar_carpeta("Ryu_Grub_02")
    fuente_item, _ = crear_fuente("Space Grotesk", 34, d, "fuente")
    fuente_pista, _ = crear_fuente("Space Grotesk", 24, d, "fuente")
    fuente_atajos, _ = crear_fuente("Space Grotesk", 28, d, "atajos", negrita=True)
    fuente_titulo, _ = crear_fuente("Space Grotesk", 68, d, "titulo", negrita=True)

    origen = Path(imagen) if imagen else IMAGEN_NAGARE
    if not origen.exists():
        sys.exit(f"No encuentro la imagen: {origen}")
    fondo = Image.open(origen).convert("RGB").resize((W, H), Image.LANCZOS)
    sombra_suave(fondo, (MENU_X - 20, MENU_Y - 20, MENU_X + MENU_ANCHO + 20, CUENTA_Y + 60))
    sombra_suave(fondo, (CENTRO_ROSTRO - 420, PISTA_Y - 22, CENTRO_ROSTRO + 420, PISTA_Y + 66), 40, 190)
    fondo.save(d / "background.png")

    barra_contorno(d, ALTO_ITEM, A_TITULO, 16)
    alto_menu = MENU_FIN - MENU_Y + 40
    ancho_centro = 1000
    x_centro = 1280 - ancho_centro // 2
    x_rostro = CENTRO_ROSTRO - ancho_centro // 2

    (d / "theme.txt").write_text(f'''# Ryu_Grub_02 · Nagare 流れ. Generado por ryu_grub.py
# titulo-labels: 2
title-text: ""
desktop-image: "background.png"
desktop-color: "#04101e"
terminal-font: "Terminus Regular 18"
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"

+ label {{
  left = {pct(x_rostro, W)}
  top = {pct(TITULO_Y, H)}
  width = {pct(ancho_centro, W)}
  align = "center"
  color = "#ffffff"
  font = "{fuente_titulo}"
  text = "{titulo}"
}}

+ label {{
  left = {pct(x_rostro + 5, W)}
  top = {pct(TITULO_Y + 6, H)}
  width = {pct(ancho_centro, W)}
  align = "center"
  color = "#000000"
  font = "{fuente_titulo}"
  text = "{titulo}"
}}

+ label {{
  left = {pct(x_rostro, W)}
  top = {pct(PISTA_Y, H)}
  width = {pct(ancho_centro, W)}
  align = "center"
  color = "#ffffff"
  font = "{fuente_atajos}"
  text = "Enter: iniciar   E: editar   C: consola"
}}

+ label {{
  left = {pct(x_rostro + 3, W)}
  top = {pct(PISTA_Y + 3, H)}
  width = {pct(ancho_centro, W)}
  align = "center"
  color = "#000000"
  font = "{fuente_atajos}"
  text = "Enter: iniciar   E: editar   C: consola"
}}

+ boot_menu {{
  left = {pct(MENU_X, W)}
  top = {pct(MENU_Y, H)}
  width = {pct(MENU_ANCHO, W)}
  height = {pct(alto_menu, H)}
  item_font = "{fuente_item}"
  item_color = "#9aa5b1"
  selected_item_color = "#ffffff"
  icon_width = 44
  icon_height = 44
  item_icon_space = 24
  item_height = {ALTO_ITEM}
  item_padding = 18
  item_spacing = {ESPACIO}
  selected_item_pixmap_style = "select_*.png"
}}

+ label {{
  id = "__timeout__"
  left = {pct(x_centro, W)}
  top = {pct(CUENTA_Y, H)}
  width = {pct(ancho_centro, W)}
  align = "center"
  color = "#35d6ff"
  font = "{fuente_pista}"
  text = "Inicio automático en %d s"
}}
''')
    print("Tema Ryu_Grub_02 listo en", d, "· título:", titulo)


IMAGEN_SHIMA = IMAGENES / "shima.jpg"


def pixmap_isla(destino, prefijo, alto, relleno, borde, grosor, radio):
    """Isla redonda con relleno translúcido: <prefijo>_w/_c/_e.png."""
    base = Image.new("RGBA", (alto * 3, alto), (0, 0, 0, 0))
    ImageDraw.Draw(base).rounded_rectangle(
        (0, 0, alto * 3 - 1, alto - 1), radio, fill=relleno, outline=borde, width=grosor)
    base.crop((0, 0, alto // 2, alto)).save(destino / f"{prefijo}_w.png")
    base.crop((alto * 3 - alto // 2, 0, alto * 3, alto)).save(destino / f"{prefijo}_e.png")
    base.crop((alto, 0, alto + 8, alto)).save(destino / f"{prefijo}_c.png")


def armar_ryu_03(imagen=None, titulo="RyuOS", items=5):
    # --- Medidas (px sobre 2560x1440). Columna de islas a la derecha ---
    # El bloque (título + menú + atajos) se centra solo en vertical: si hay más
    # entradas (items) el bloque crece parejo hacia arriba y hacia abajo.
    COL_X, COL_ANCHO = 1560, 880
    ALTO_TIT, ALTO_ITEM, ESPACIO, ALTO_PISTA = 130, 68, 18, 80
    HUECO = 100                      # aire entre título-menú y menú-atajos (el mismo)
    BAJAR = 16                       # desplazamiento general hacia abajo
    SANGRIA = 40                     # el menú es 2*SANGRIA px más angosto que el título y los atajos
    PASO = ALTO_ITEM + ESPACIO
    MAX_ITEMS = (H - 160 - ALTO_TIT - ALTO_PISTA - 2 * HUECO + ESPACIO) // PASO
    N_ITEMS = max(3, min(items, MAX_ITEMS))
    ALTO_MENU = N_ITEMS * PASO - ESPACIO               # alto visible de las islas
    TOTAL = ALTO_TIT + HUECO + ALTO_MENU + HUECO + ALTO_PISTA
    TIT_Y = (H - TOTAL) // 2 + BAJAR
    MENU_Y = TIT_Y + ALTO_TIT + HUECO
    PISTA_Y = MENU_Y + ALTO_MENU + HUECO
    CUENTA_Y = PISTA_Y + ALTO_PISTA + 26

    d = preparar_carpeta("Ryu_Grub_03")
    fuente_item, ttf = crear_fuente("Space Grotesk", 32, d, "fuente")
    fuente_cuenta, _ = crear_fuente("Space Grotesk", 24, d, "fuente")
    fuente_titulo, _ = crear_fuente("Space Grotesk", 64, d, "titulo", negrita=True)
    fuente_atajos, _ = crear_fuente("Space Grotesk", 26, d, "atajos", negrita=True)
    top_titulo = tope_centrado(ttf, d / "titulo-64.pf2", 64, TIT_Y + ALTO_TIT / 2)
    top_atajos = tope_centrado(ttf, d / "atajos-26.pf2", 26, PISTA_Y + ALTO_PISTA / 2)

    origen = Path(imagen) if imagen else IMAGEN_SHIMA
    if not origen.exists():
        sys.exit(f"No encuentro la imagen: {origen}")
    img = Image.open(origen).convert("RGB")
    fondo = Image.new("RGB", (W, H), img.getpixel((6, 6)))     # la imagen es cuadrada: se rellena con su color
    lado = H
    cuadro = img.resize((lado, lado), Image.LANCZOS)
    mascara = Image.new("L", (lado, lado), 255)
    dm = ImageDraw.Draw(mascara)
    for k in range(160):                                       # bordes laterales difuminados
        v = int(255 * k / 160)
        dm.line((k, 0, k, lado), fill=v)
        dm.line((lado - 1 - k, 0, lado - 1 - k, lado), fill=v)
    fondo.paste(cuadro, (110, 0), mascara)
    isla = dict(radio=26, relleno=(6, 20, 36, 215), borde=A_TITULO + (120,))
    tarjeta_vidrio(fondo, (COL_X, TIT_Y, COL_X + COL_ANCHO, TIT_Y + ALTO_TIT), **isla)
    tarjeta_vidrio(fondo, (COL_X, PISTA_Y, COL_X + COL_ANCHO, PISTA_Y + ALTO_PISTA), **isla)
    fondo.save(d / "background.png")

    pixmap_isla(d, "item", ALTO_ITEM, (6, 20, 36, 215), A_TITULO + (110,), 2, 22)
    pixmap_isla(d, "select", ALTO_ITEM, A_TITULO + (95,), A_TITULO + (255,), 3, 22)

    # item_padding = 0: GRUB encoge la lista por ese valor en los 4 lados; en 0 las
    # islas del menú miden lo mismo que las del título y los atajos.
    # La altura exacta (+2) hace que se vean N_ITEMS entradas; si hay más, GRUB desplaza.
    (d / "theme.txt").write_text(f'''# Ryu_Grub_03 · Shima 島 (islas). Generado por ryu_grub.py
# titulo-labels: 1
title-text: ""
desktop-image: "background.png"
desktop-color: "#06101c"
terminal-font: "Terminus Regular 18"
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"

+ label {{
  left = {pct(COL_X, W)}
  top = {pct(top_titulo, H)}
  width = {pct(COL_ANCHO, W)}
  align = "center"
  color = "#35d6ff"
  font = "{fuente_titulo}"
  text = "{titulo}"
}}

+ boot_menu {{
  left = {pct(COL_X + SANGRIA, W)}
  top = {pct(MENU_Y, H)}
  width = {pct(COL_ANCHO - 2 * SANGRIA, W)}
  height = {pct(ALTO_MENU + 2, H)}
  item_font = "{fuente_item}"
  item_color = "#a9b4c0"
  selected_item_color = "#ffffff"
  icon_width = 40
  icon_height = 40
  item_icon_space = 22
  item_height = {ALTO_ITEM}
  item_padding = 0
  item_spacing = {ESPACIO}
  item_pixmap_style = "item_*.png"
  selected_item_pixmap_style = "select_*.png"
}}

+ label {{
  left = {pct(COL_X, W)}
  top = {pct(top_atajos, H)}
  width = {pct(COL_ANCHO, W)}
  align = "center"
  color = "#e6f4ff"
  font = "{fuente_atajos}"
  text = "Enter: iniciar   E: editar   C: consola"
}}

+ label {{
  id = "__timeout__"
  left = {pct(COL_X, W)}
  top = {pct(CUENTA_Y, H)}
  width = {pct(COL_ANCHO, W)}
  align = "center"
  color = "#35d6ff"
  font = "{fuente_cuenta}"
  text = "Inicio automático en %d s"
}}
''')
    print("Tema Ryu_Grub_03 listo en", d, f"· título: {titulo} · entradas visibles: {N_ITEMS}")


FUENTE_ARCADE = BASE / "fuentes" / "PressStart2P-Regular.ttf"     # SIL OFL (ver fuentes/)
ARC_AMARILLO = (255, 212, 0)
ARC_AZUL = (33, 33, 255)
ARC_PELLET = (255, 184, 174)


def crear_fuente_ttf(ruta, tam, destino, etiqueta):
    out = destino / f"{etiqueta}-{tam}.pf2"
    subprocess.run(["grub-mkfont", "-s", str(tam), "-o", str(out), str(ruta)],
                   check=True, capture_output=True)
    return pf2_nombre(out)


def pixmap_pixel(destino, prefijo, alto, color, corte=6):
    """Barra con esquinas escalonadas (estilo píxel). color=None -> transparente."""
    ancho = alto * 3
    base = Image.new("RGBA", (ancho, alto), (0, 0, 0, 0))
    if color:
        c, a, b = corte, ancho, alto
        pts = [(2*c, 0), (a-2*c, 0), (a-2*c, c), (a-c, c), (a-c, 2*c), (a, 2*c),
               (a, b-2*c), (a-c, b-2*c), (a-c, b-c), (a-2*c, b-c), (a-2*c, b),
               (2*c, b), (2*c, b-c), (c, b-c), (c, b-2*c), (0, b-2*c),
               (0, 2*c), (c, 2*c), (c, c), (2*c, c)]
        ImageDraw.Draw(base).polygon(pts, fill=color + (255,))
    base.crop((0, 0, alto // 2, alto)).save(destino / f"{prefijo}_w.png")
    base.crop((ancho - alto // 2, 0, ancho, alto)).save(destino / f"{prefijo}_e.png")
    base.crop((alto, 0, alto + 8, alto)).save(destino / f"{prefijo}_c.png")


def fila_pellets(dib, x0, x1, cy, paso=50, medio=5, grande=14):
    """Hilera de bolitas con una grande en cada extremo (decoración genérica de arcade)."""
    x = x0 + paso
    while x < x1 - paso:
        dib.rectangle((x - medio, cy - medio, x + medio - 1, cy + medio - 1), fill=ARC_PELLET)
        x += paso
    for px in (x0 + grande, x1 - grande):
        dib.ellipse((px - grande, cy - grande, px + grande, cy + grande), fill=ARC_PELLET)


def armar_ryu_04(imagen=None, titulo="RyuOS", items=5):
    # --- Medidas (px sobre 2560x1440). Marco a pantalla completa; en el centro, la "casa" (caja
    # con puerta rosa) que contiene el título arriba y el menú debajo. Los atajos van bajo la caja.
    # La fuente de píxeles solo es nítida en múltiplos de 8 (16, 24, 64): los textos no se escalan. ---
    CAJA_ANCHO = 1160
    X0 = (W - CAJA_ANCHO) // 2
    X1 = X0 + CAJA_ANCHO
    ALTO_ITEM, ESPACIO = 60, 30
    PASO = ALTO_ITEM + ESPACIO
    PAD_SUP, ZONA_TIT, ZONA_MENU, PAD_INF = 44, 150, 50, 66      # dentro de la caja
    SEP_PISTA, ALTO_PISTA = 76, 30                               # atajos, fuera de la caja
    FIJO = PAD_SUP + ZONA_TIT + ZONA_MENU + PAD_INF + SEP_PISTA + ALTO_PISTA
    MAX_ITEMS = (H - 2 * 130 - FIJO + ESPACIO) // PASO
    N_ITEMS = max(3, min(items, MAX_ITEMS))
    ALTO_MENU = N_ITEMS * PASO - ESPACIO
    ALTO_CAJA = PAD_SUP + ZONA_TIT + ZONA_MENU + ALTO_MENU + PAD_INF
    Y0 = (H - (ALTO_CAJA + SEP_PISTA + ALTO_PISTA)) // 2
    Y1 = Y0 + ALTO_CAJA
    TIT_CY = Y0 + PAD_SUP + ZONA_TIT // 2
    MENU_Y = Y0 + PAD_SUP + ZONA_TIT + ZONA_MENU
    CUENTA_CY = Y1 - PAD_INF // 2
    PISTA_CY = Y1 + SEP_PISTA + ALTO_PISTA // 2

    if not FUENTE_ARCADE.exists():
        sys.exit(f"Falta la fuente {FUENTE_ARCADE} (Press Start 2P).")
    d = preparar_carpeta("Ryu_Grub_04")
    f_item = crear_fuente_ttf(FUENTE_ARCADE, 24, d, "arcade")
    f_pista = crear_fuente_ttf(FUENTE_ARCADE, 24, d, "arcade")
    f_cuenta = crear_fuente_ttf(FUENTE_ARCADE, 16, d, "arcade")
    f_titulo = crear_fuente_ttf(FUENTE_ARCADE, 64, d, "arcade")
    top_titulo = tope_centrado(FUENTE_ARCADE, d / "arcade-64.pf2", 64, TIT_CY)
    top_pista = tope_centrado(FUENTE_ARCADE, d / "arcade-24.pf2", 24, PISTA_CY)
    top_cuenta = tope_centrado(FUENTE_ARCADE, d / "arcade-16.pf2", 16, CUENTA_CY)

    # Atajos: fuente monoespaciada (1 em por letra) → dos labels con el mismo texto, uno solo con
    # las teclas (blanco) y otro solo con las descripciones (amarillo), el resto espacios.
    partes = [("Enter:", 1), (" iniciar", 2), ("  ", 0), ("E:", 1), (" editar", 2), ("  ", 0), ("C:", 1), (" consola", 2)]
    txt_teclas = "".join(t if k == 1 else " " * len(t) for t, k in partes)
    txt_desc = "".join(t if k == 2 else " " * len(t) for t, k in partes)
    pista_ancho = len(txt_teclas) * 24
    pista_x = (W - pista_ancho) // 2

    ROSA = (255, 184, 255)
    fondo = Image.new("RGB", (W, H), (5, 5, 16))
    dib = ImageDraw.Draw(fondo)
    ME = 40                                                  # marco de pantalla completa
    dib.rounded_rectangle((ME, ME, W - ME - 1, H - ME - 1), 52, outline=ARC_AZUL, width=8)
    dib.rounded_rectangle((ME + 22, ME + 22, W - ME - 23, H - ME - 23), 36, outline=ARC_AZUL, width=8)
    # caja central de doble línea con puerta rosa arriba
    dib.rounded_rectangle((X0, Y0, X1 - 1, Y1 - 1), 40, outline=ARC_AZUL, width=8)
    dib.rounded_rectangle((X0 + 22, Y0 + 22, X1 - 23, Y1 - 23), 26, outline=ARC_AZUL, width=8)
    cx = W // 2
    dib.rectangle((cx - 110, Y0 - 2, cx + 110, Y0 + 32), fill=(5, 5, 16))
    dib.rectangle((cx - 110, Y0 + 11, cx + 110, Y0 + 19), fill=ROSA)
    # --- Laberinto de diseño propio (simétrico). Todo sobre una rejilla de 40 px anclada al centro:
    # los pasillos van por líneas de la rejilla y los muros dejan 40 px a cada lado, así los
    # puntos nunca se montan ni se pegan en los cruces. ---
    paredes = [(160, 160, 360, 240), (440, 160, 760, 240), (1120, 160, 1440, 240),
               (160, 320, 280, 600), (360, 320, 600, 400), (360, 480, 440, 960)]
    todas = set()
    for (a, b_, c_, d_) in paredes:
        for (x_a, x_b) in ((a, c_), (W - c_, W - a)):
            todas.add((x_a, b_, x_b, d_))
            todas.add((x_a, H - d_, x_b, H - b_))
    todas = list(todas)
    for (a, b_, c_, d_) in todas:
        dib.rounded_rectangle((a, b_, c_, d_), 24, outline=ARC_AZUL, width=5)
        dib.rounded_rectangle((a + 10, b_ + 10, c_ - 10, d_ - 10), 14, outline=ARC_AZUL, width=5)
    libres = [(X0 - 50, Y0 - 50, X1 + 50, Y1 + SEP_PISTA + ALTO_PISTA + 40)]
    pasillos = [(120, 120, 1280, 120), (120, 280, 640, 280), (120, 720, 320, 720),
                (120, 120, 120, 1320), (320, 280, 320, 1160), (480, 280, 480, 1160),
                (640, 280, 640, 1160), (400, 120, 400, 280), (800, 120, 800, 280),
                (1080, 120, 1080, 280)]
    grandes = {(120, 280), (W - 120, 280), (120, H - 280), (W - 120, H - 280)}
    puntos = set()
    for (x_a, y_a, x_b, y_b) in pasillos:
        n = max(abs(x_b - x_a), abs(y_b - y_a)) // 40
        for t in range(n + 1):
            x_ = x_a + (x_b - x_a) * t // max(n, 1)
            y_ = y_a + (y_b - y_a) * t // max(n, 1)
            for xx in (x_, W - x_):
                for yy in (y_, H - y_):
                    puntos.add((xx, yy))
    for (px, py) in sorted(puntos):
        if (px, py) in grandes:
            continue
        if any(a - 24 <= px <= c_ + 24 and b_ - 24 <= py <= d_ + 24 for (a, b_, c_, d_) in todas + libres):
            continue
        dib.rectangle((px - 4, py - 4, px + 3, py + 3), fill=(255, 190, 160))
    for (gx, gy) in grandes:
        dib.ellipse((gx - 15, gy - 15, gx + 15, gy + 15), fill=(255, 190, 160))
    barrido = Image.new("L", (W, H), 0)
    db = ImageDraw.Draw(barrido)
    for y in range(0, H, 4):
        db.rectangle((0, y, W, y + 1), fill=38)
    fondo.paste((0, 0, 0), mask=barrido)
    fondo.save(d / "background.png")

    pixmap_pixel(d, "item", ALTO_ITEM, None)
    pixmap_pixel(d, "select", ALTO_ITEM, ARC_AMARILLO, 6)

    # Orden de los labels: GRUB dibuja primero el último (la sombra va después del texto).
    (d / "theme.txt").write_text(f'''# Ryu_Grub_04 · Arcade. Generado por ryu_grub.py
# titulo-labels: 2
title-text: ""
desktop-image: "background.png"
desktop-color: "#050510"
terminal-font: "Terminus Regular 18"
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"

+ label {{
  left = {pct(X0, W)}
  top = {pct(top_titulo, H)}
  width = {pct(CAJA_ANCHO, W)}
  align = "center"
  color = "#ffd400"
  font = "{f_titulo}"
  text = "{titulo}"
}}

+ label {{
  left = {pct(X0 + 8, W)}
  top = {pct(top_titulo + 8, H)}
  width = {pct(CAJA_ANCHO, W)}
  align = "center"
  color = "#2121ff"
  font = "{f_titulo}"
  text = "{titulo}"
}}

+ label {{
  id = "__timeout__"
  left = {pct(X0, W)}
  top = {pct(top_cuenta, H)}
  width = {pct(CAJA_ANCHO, W)}
  align = "center"
  color = "#ffb8ff"
  font = "{f_cuenta}"
  text = "Inicio en %d s"
}}

+ boot_menu {{
  left = {pct(X0 + 50, W)}
  top = {pct(MENU_Y, H)}
  width = {pct(CAJA_ANCHO - 100, W)}
  height = {pct(ALTO_MENU + 2, H)}
  item_font = "{f_item}"
  item_color = "#00e5e5"
  selected_item_color = "#000000"
  icon_width = 40
  icon_height = 40
  item_icon_space = 24
  item_height = {ALTO_ITEM}
  item_padding = 0
  item_spacing = {ESPACIO}
  item_pixmap_style = "item_*.png"
  selected_item_pixmap_style = "select_*.png"
}}

+ label {{
  left = {pct(pista_x, W)}
  top = {pct(top_pista, H)}
  width = {pct(pista_ancho + 24, W)}
  align = "left"
  color = "#ffffff"
  font = "{f_pista}"
  text = "{txt_teclas}"
}}

+ label {{
  left = {pct(pista_x, W)}
  top = {pct(top_pista, H)}
  width = {pct(pista_ancho + 24, W)}
  align = "left"
  color = "#ffd400"
  font = "{f_pista}"
  text = "{txt_desc}"
}}
''')
    print("Tema Ryu_Grub_04 listo en", d, f"· título: {titulo} · entradas visibles: {N_ITEMS}")

IMAGEN_OBSIDIANA = IMAGENES / "obsidiana.png"


def logo_hexagono(imagen, radio, grosor=6):
    """Logo dentro de un hexágono (punta arriba) con borde cian y brillo suave. Devuelve RGBA."""
    k = 4                                                      # supersampling para bordes limpios
    lado = (2 * radio + 80) * k
    c = lado // 2
    R = radio * k
    pts = [(c + R * math.cos(math.radians(-90 + 60 * i)), c + R * math.sin(math.radians(-90 + 60 * i)))
           for i in range(6)]
    mascara = Image.new("L", (lado, lado), 0)
    ImageDraw.Draw(mascara).polygon(pts, fill=255)
    capa = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    capa.paste((7, 12, 18, 255), mask=mascara)                  # interior obsidiana (el PNG es transparente)
    logo = Image.open(imagen).convert("RGBA")
    d_logo = int(radio * 2 * 0.87) * k                        # el aro del logo queda dentro del hexágono
    logo = logo.resize((d_logo, int(d_logo * logo.height / logo.width)), Image.LANCZOS)
    cap_logo = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
    cap_logo.paste(logo, (c - logo.width // 2, c - logo.height // 2))
    alfa = ImageChops.multiply(cap_logo.getchannel("A"), mascara)
    cap_logo.putalpha(alfa)
    capa.alpha_composite(cap_logo)
    dr = ImageDraw.Draw(capa)
    dr.line(pts + [pts[0], pts[1]], fill=A_TITULO + (255,), width=grosor * k, joint="curve")
    pts2 = [(c + (R + 26 * k) * math.cos(math.radians(-90 + 60 * i)),
             c + (R + 26 * k) * math.sin(math.radians(-90 + 60 * i))) for i in range(6)]
    dr.line(pts2 + [pts2[0], pts2[1]], fill=A_TITULO + (90,), width=2 * k, joint="curve")
    capa = capa.resize((lado // k, lado // k), Image.LANCZOS)
    brillo = Image.new("RGBA", capa.size, (0, 0, 0, 0))
    halo = Image.new("L", capa.size, 0)
    ImageDraw.Draw(halo).polygon([(x / k, y / k) for x, y in pts], outline=255, width=10)
    halo = halo.filter(ImageFilter.GaussianBlur(18)).point(lambda v: min(255, v * 2))
    brillo.paste(A_TITULO + (255,), mask=halo.point(lambda v: int(v * 0.55)))
    brillo.alpha_composite(capa)
    return brillo


def armar_ryu_05(imagen=None, titulo="RyuOS", items=5):
    # --- Minimalista: todo centrado. Logo en hexágono → título → menú → atajos. Si hay más
    # entradas el bloque crece parejo hacia arriba y abajo. ---
    RADIO = 200
    ALTO_HEX = 2 * RADIO
    ALTO_TIT, ALTO_ITEM, ESPACIO, ALTO_PISTA, ALTO_CUENTA = 70, 64, 14, 36, 30
    G1, G2, G3 = 44, 56, 60
    MENU_ANCHO = 900
    PASO = ALTO_ITEM + ESPACIO
    FIJO = ALTO_HEX + G1 + ALTO_TIT + G2 + G3 + ALTO_PISTA + 20 + ALTO_CUENTA
    MAX_ITEMS = (H - 160 - FIJO + ESPACIO) // PASO
    N_ITEMS = max(3, min(items, MAX_ITEMS))
    ALTO_MENU = N_ITEMS * PASO - ESPACIO
    TOTAL = FIJO + ALTO_MENU
    Y0 = (H - TOTAL) // 2
    HEX_CY = Y0 + RADIO
    TIT_CY = Y0 + ALTO_HEX + G1 + ALTO_TIT // 2
    MENU_Y = Y0 + ALTO_HEX + G1 + ALTO_TIT + G2
    PISTA_CY = MENU_Y + ALTO_MENU + G3 + ALTO_PISTA // 2
    CUENTA_CY = PISTA_CY + ALTO_PISTA // 2 + 20 + ALTO_CUENTA // 2
    MENU_X = (W - MENU_ANCHO) // 2

    origen = Path(imagen) if imagen else IMAGEN_OBSIDIANA
    if not origen.exists():
        sys.exit(f"No encuentro la imagen: {origen}")
    d = preparar_carpeta("Ryu_Grub_05")
    f_item, ttf = crear_fuente("Space Grotesk", 32, d, "fuente")
    f_cuenta, _ = crear_fuente("Space Grotesk", 24, d, "fuente")
    f_titulo, _ = crear_fuente("Space Grotesk", 56, d, "titulo", negrita=True)
    f_pista, _ = crear_fuente("Space Grotesk", 26, d, "pista")
    top_titulo = tope_centrado(ttf, d / "titulo-56.pf2", 56, TIT_CY)
    top_pista = tope_centrado(ttf, d / "pista-26.pf2", 26, PISTA_CY)
    top_cuenta = tope_centrado(ttf, d / "fuente-24.pf2", 24, CUENTA_CY)

    # Fondo obsidiana: negro azulado con un resplandor muy tenue detrás del logo
    fondo = Image.new("RGB", (W, H), (5, 7, 11))
    resp = Image.new("L", (W, H), 0)
    ImageDraw.Draw(resp).ellipse((W // 2 - 520, HEX_CY - 520, W // 2 + 520, HEX_CY + 520), fill=70)
    resp = resp.filter(ImageFilter.GaussianBlur(220))
    fondo.paste((14, 38, 52), mask=resp)
    hexa = logo_hexagono(origen, RADIO)
    fondo.paste(hexa, (W // 2 - hexa.width // 2, HEX_CY - hexa.height // 2), hexa)
    fondo.save(d / "background.png")

    pixmap_isla(d, "item", ALTO_ITEM, (0, 0, 0, 0), (0, 0, 0, 0), 0, 14)
    pixmap_isla(d, "select", ALTO_ITEM, A_TITULO + (30,), A_TITULO + (230,), 2, 14)

    (d / "theme.txt").write_text(f'''# Ryu_Grub_05 · Obsidiana (minimalista). Generado por ryu_grub.py
# titulo-labels: 1
title-text: ""
desktop-image: "background.png"
desktop-color: "#05070b"
terminal-font: "Terminus Regular 18"
terminal-left: "0"
terminal-top: "0"
terminal-width: "100%"
terminal-height: "100%"
terminal-border: "0"

+ label {{
  left = {pct(MENU_X, W)}
  top = {pct(top_titulo, H)}
  width = {pct(MENU_ANCHO, W)}
  align = "center"
  color = "#ffffff"
  font = "{f_titulo}"
  text = "{titulo}"
}}

+ boot_menu {{
  left = {pct(MENU_X, W)}
  top = {pct(MENU_Y, H)}
  width = {pct(MENU_ANCHO, W)}
  height = {pct(ALTO_MENU + 2, H)}
  item_font = "{f_item}"
  item_color = "#8b97a5"
  selected_item_color = "#ffffff"
  icon_width = 36
  icon_height = 36
  item_icon_space = 22
  item_height = {ALTO_ITEM}
  item_padding = 0
  item_spacing = {ESPACIO}
  item_pixmap_style = "item_*.png"
  selected_item_pixmap_style = "select_*.png"
}}

+ label {{
  left = {pct(MENU_X, W)}
  top = {pct(top_pista, H)}
  width = {pct(MENU_ANCHO, W)}
  align = "center"
  color = "#7d8996"
  font = "{f_pista}"
  text = "Enter: iniciar     E: editar     C: consola"
}}

+ label {{
  id = "__timeout__"
  left = {pct(MENU_X, W)}
  top = {pct(top_cuenta, H)}
  width = {pct(MENU_ANCHO, W)}
  align = "center"
  color = "#35d6ff"
  font = "{f_cuenta}"
  text = "Inicio automático en %d s"
}}
''')
    print("Tema Ryu_Grub_05 listo en", d, f"· título: {titulo} · entradas visibles: {N_ITEMS}")


TEMAS = {"Ryu_Grub_01": armar_ryu_01, "Ryu_Grub_02": armar_ryu_02,
         "Ryu_Grub_03": armar_ryu_03, "Ryu_Grub_04": armar_ryu_04,
         "Ryu_Grub_05": armar_ryu_05}


def poner_nombre(tema, texto):
    """Cambia el título (RyuOS) de un tema ya armado. Lo usará el instalador."""
    import re
    texto = texto.replace('"', "").replace("\\", "")
    ruta = THEMES / tema / "theme.txt"
    t = ruta.read_text()
    m = re.search(r"# titulo-labels: (\d+)", t)
    if not m:
        sys.exit(f"El tema {tema} no tiene título editable (solo Ryu_Grub_02 en adelante).")
    n = int(m.group(1))     # los primeros n labels son el título (y su sombra, si la hay)
    nuevo, hechos = re.subn(r'(\+ label \{\n(?:(?!\+ ).*\n)*?\s*text = ")[^"]*(")',
                            lambda mm: mm.group(1) + texto + mm.group(2), t, count=n)
    if hechos < n:
        sys.exit(f"No pude cambiar el título de {tema}.")
    ruta.write_text(nuevo)
    print(f"Título de {tema}: {texto}")


MENU_EJEMPLO = [
    "menuentry 'CachyOS Linux' --class cachyos --class gnu-linux --class gnu --class os { true }",
    "submenu 'Opciones avanzadas para CachyOS Linux' --class cachyos --class gnu-linux --class gnu --class os { menuentry 'linux-cachyos' { true } }",
    "menuentry 'RyuOS (KDE)' --class cachyos { true }",
    "menuentry 'UEFI Firmware Settings' --class efi { true }",
    "submenu 'CachyOS Linux snapshots' --class snapshots { menuentry 'snapshot' { true } }",
]


def ver(nombre, captura=None):
    if not (THEMES / nombre / "theme.txt").exists():
        sys.exit(f"El tema {nombre} no existe todavía: primero 'armar {nombre}'.")
    w = Path("/tmp/ryu-grub-preview")
    shutil.rmtree(w, ignore_errors=True)
    (w / "iso/boot/grub/themes").mkdir(parents=True)
    shutil.copytree(THEMES / nombre, w / "iso/boot/grub/themes" / nombre)
    cfg = [
        "set timeout=-1",
        "set gfxmode=2560x1440,1920x1080,auto",
        "insmod all_video", "insmod gfxterm", "insmod png",
    ] + [f"loadfont /boot/grub/themes/{nombre}/{f.name}"
         for f in sorted((THEMES / nombre).glob("*.pf2"))] + [
        f'set gfxterm_font="{pf2_nombre(THEMES / nombre / "terminus-18.pf2")}"',
        f"set theme=/boot/grub/themes/{nombre}/theme.txt",
        "export theme", "serial --unit=0 --speed=115200",
        "terminal_output gfxterm serial",
    ] + MENU_EJEMPLO
    (w / "iso/boot/grub/grub.cfg").write_text("\n".join(cfg) + "\n")
    subprocess.run(["grub-mkrescue", "-o", str(w / "preview.iso"), str(w / "iso")],
                   check=True, capture_output=True)
    shutil.copy("/usr/share/edk2/x64/OVMF_VARS.4m.fd", w)
    log = w / "serial.log"
    if captura:                                      # modo sin ventana: GRUB se abre, se saca la foto y se cierra
        import time
        ppm = w / "pantalla.ppm"
        p = subprocess.Popen([
            "qemu-system-x86_64", "-machine", "q35,accel=kvm:tcg", "-cpu", "max", "-m", "1G",
            "-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd",
            "-drive", f"if=pflash,format=raw,file={w}/OVMF_VARS.4m.fd",
            "-cdrom", str(w / "preview.iso"), "-boot", "d",
            "-vga", "none", "-device", "VGA,vgamem_mb=64",
            "-serial", f"file:{log}", "-display", "none", "-monitor", "stdio"],
            stdin=subprocess.PIPE, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(18)
        p.stdin.write(f"screendump {ppm}\n".encode()); p.stdin.flush()
        time.sleep(2)
        p.stdin.write(b"quit\n"); p.stdin.flush()
        try:
            p.wait(timeout=15)
        except subprocess.TimeoutExpired:
            p.kill()
        if not ppm.exists():
            print(f"  ✗ {nombre}: no se pudo sacar la captura")
            return
        captura.parent.mkdir(parents=True, exist_ok=True)
        Image.open(ppm).convert("RGB").resize((1280, 720), Image.LANCZOS).save(captura, optimize=True)
        print(f"  ✓ {nombre} → {captura}")
        return
    print("Se abre QEMU: haz la captura con Spectacle y cierra la ventana.")
    subprocess.run([
        "qemu-system-x86_64", "-machine", "q35,accel=kvm:tcg", "-cpu", "max", "-m", "1G",
        "-drive", "if=pflash,format=raw,readonly=on,file=/usr/share/edk2/x64/OVMF_CODE.4m.fd",
        "-drive", f"if=pflash,format=raw,file={w}/OVMF_VARS.4m.fd",
        "-cdrom", str(w / "preview.iso"), "-boot", "d",
        "-vga", "none", "-device", "VGA,vgamem_mb=64",
        "-serial", f"file:{log}",
        "-display", "gtk,zoom-to-fit=on"])
    import re
    txt = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", log.read_text(errors="replace")) if log.exists() else ""
    lineas = [l.strip() for l in txt.splitlines() if "error" in l.lower() or "theme" in l.lower()]
    print("--- Mensajes de GRUB (errores del tema) ---")
    print("\n".join(lineas[:15]) if lineas else "(GRUB no mostró errores)")


def traer_imagenes():
    """Copia al repositorio (grub/imagenes) los originales que usan los temas, ya reducidos."""
    def plano(s):
        return unicodedata.normalize("NFC", s).lower()
    try:
        fotos = subprocess.run(["xdg-user-dir", "PICTURES"], capture_output=True, text=True).stdout.strip()
    except OSError:
        fotos = ""
    raiz = Path(fotos) if fotos else Path.home() / "Imágenes"
    hallados = {}
    for ruta in sorted(raiz.rglob("*")):
        if ruta.suffix.lower() == ".png":
            hallados.setdefault(plano(ruta.name), ruta)
    IMAGENES.mkdir(exist_ok=True)
    faltan = []
    for destino, original in ORIGINALES.items():
        ruta = hallados.get(plano(original))
        if not ruta:
            faltan.append(original)
            continue
        img = Image.open(ruta)
        img.thumbnail((W, W), Image.LANCZOS)
        if destino.endswith(".jpg"):
            img.convert("RGB").save(IMAGENES / destino, quality=95, subsampling=0)
        else:
            img.save(IMAGENES / destino, optimize=True)
        print(f"  ✓ {original} -> grub/imagenes/{destino}")
    if faltan:
        sys.exit("  ✗ No encontré en " + str(raiz) + ": " + ", ".join(faltan))


def main():
    args = sys.argv[1:]
    titulo = "RyuOS"
    if "--nombre" in args:
        i = args.index("--nombre")
        if i + 1 >= len(args):
            sys.exit("Falta el texto después de --nombre")
        titulo = args[i + 1]
        del args[i:i + 2]
    items = 5
    if "--items" in args:
        i = args.index("--items")
        if i + 1 >= len(args) or not args[i + 1].isdigit():
            sys.exit("Falta el número después de --items")
        items = int(args[i + 1])
        del args[i:i + 2]
    if args == ["imagenes"]:
        return traer_imagenes()
    if args == ["capturas"]:
        print("Sacando la vista previa de cada tema (unos 20 s por tema)...")
        for nombre in TEMAS:
            if not (THEMES / nombre / "theme.txt").exists():
                TEMAS[nombre](None, titulo, items)
            ver(nombre, captura=BASE / "previews" / f"{nombre}.png")
        return
    if len(args) == 3 and args[0] == "nombre" and args[1] in TEMAS:
        return poner_nombre(args[1], args[2])
    if len(args) not in (2, 3) or args[0] not in ("armar", "ver", "todo") \
            or args[1] not in TEMAS:
        sys.exit(f"Uso: ryu_grub.py armar|ver|todo <{'|'.join(TEMAS)}> [imagen] [--nombre Texto] [--items N]\n"
                 f"     ryu_grub.py nombre <tema> <Texto>")
    accion, nombre = args[0], args[1]
    imagen = args[2] if len(args) == 3 else None
    if accion in ("armar", "todo"):
        TEMAS[nombre](imagen, titulo, items)
    if accion in ("ver", "todo"):
        ver(nombre)


main()
