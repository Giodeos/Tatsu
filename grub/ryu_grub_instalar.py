#!/usr/bin/env python3
"""Tatsu · paso OPCIONAL del instalador: elegir e instalar un tema de GRUB (tarea 4.33).

Por defecto SOLO SIMULA (no cambia nada del sistema). Para aplicar de verdad: --aplicar.

  python3 ryu_grub_instalar.py                       -> pregunta todo y simula
  python3 ryu_grub_instalar.py --tema Ryu_Grub_05 --nombre RyuOS --simular
  python3 ryu_grub_instalar.py --tema Ryu_Grub_05 --nombre RyuOS --aplicar
  python3 ryu_grub_instalar.py --restaurar           -> vuelve al último respaldo

Opciones: --tema Ryu_Grub_0N  --nombre Texto  --menu mostrar|oculto  --espera N (segundos)
          --sin-vista-previa

Se ejecuta como usuario normal; pide la contraseña (sudo) solo al aplicar.
"""
import argparse
import datetime
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

BASE = Path(__file__).resolve().parent
SALIDA = Path.home() / ".cache/tatsu/grub"      # aquí se arma el tema (no se toca el repositorio)
PREVIEWS = BASE / "previews"
RESPALDOS = Path("/var/lib/ryu-grub")
DEFAULT_GRUB = Path("/etc/default/grub")
TEMAS = {
    "Ryu_Grub_01": "Ryū · dragón con tarjeta de vidrio",
    "Ryu_Grub_02": "Nagare · dragón a pantalla completa",
    "Ryu_Grub_03": "Shima · islas con el dragón a la izquierda",
    "Ryu_Grub_04": "Arcade · laberinto retro",
    "Ryu_Grub_05": "Obsidiana · minimalista con logo en hexágono",
}


# ---------- utilidades puras (se pueden probar sin tocar el sistema) ----------

def contar_entradas(cfg_texto):
    """Entradas de primer nivel del menú (menuentry y submenu sin sangría)."""
    return len(re.findall(r"^(?:menuentry|submenu)\s", cfg_texto, flags=re.M))


def titulos(cfg_texto):
    return set(m.group(2) for m in re.finditer(r"menuentry\s+(['\"])(.*?)\1", cfg_texto))


def editar_default(texto, valores):
    """Pone/reemplaza claves de /etc/default/grub. Si la clave ya está activa se reemplaza esa
    línea (las demás repetidas se comentan); si solo está comentada, se agrega la nueva debajo."""
    lineas = texto.splitlines()
    for clave, valor in valores.items():
        activa = re.compile(rf"^\s*{re.escape(clave)}=")
        comentada = re.compile(rf"^\s*#\s*{re.escape(clave)}=")
        nueva = f"{clave}={valor}"
        idx = [i for i, l in enumerate(lineas) if activa.match(l)]
        if idx:
            lineas[idx[0]] = nueva
            for i in idx[1:]:
                lineas[i] = "# (Ryu) " + lineas[i]
        else:
            com = [i for i, l in enumerate(lineas) if comentada.match(l)]
            if com:
                lineas.insert(com[-1] + 1, nueva)
            else:
                lineas.append(nueva)
    return "\n".join(lineas) + "\n"


def verificar(cfg_texto, tema, antes):
    """Devuelve (ok, mensajes) tras regenerar grub.cfg."""
    msgs, ok = [], True
    if f"/themes/{tema}/theme.txt" not in cfg_texto:
        ok = False
        msgs.append(f"✗ grub.cfg no apunta al tema {tema}")
    else:
        msgs.append(f"✓ grub.cfg usa el tema {tema}")
    fuentes = re.findall(rf"loadfont\s+\S*/themes/{tema}/\S+\.pf2", cfg_texto)
    if not fuentes:
        ok = False
        msgs.append("✗ no se cargan las fuentes del tema (loadfont)")
    else:
        msgs.append(f"✓ se cargan {len(fuentes)} fuentes del tema")
    perdidas = sorted(antes - titulos(cfg_texto))
    if perdidas:
        ok = False
        msgs.append("✗ entradas que ya no están: " + ", ".join(perdidas))
    else:
        msgs.append("✓ todas las entradas anteriores siguen en el menú")
    return ok, msgs


# ---------- ejecución ----------

def sudo(*cmd, entrada=None, captura=False):
    return subprocess.run(["sudo", *cmd], input=entrada, text=True, check=True,
                          capture_output=captura)


def preguntar(texto, por_defecto=""):
    print(texto, end="", flush=True)
    r = input().strip()
    return r or por_defecto


def nombre_del_sistema():
    try:
        for l in Path("/etc/os-release").read_text().splitlines():
            if l.startswith("NAME="):
                return l.split("=", 1)[1].strip('"')
    except OSError:
        pass
    return "RyuOS"


def armar_tema(tema, nombre, items):
    SALIDA.mkdir(parents=True, exist_ok=True)
    r = subprocess.run([sys.executable, str(BASE / "ryu_grub.py"), "armar", tema,
                        "--nombre", nombre, "--items", str(items)],
                       capture_output=True, text=True,
                       env={**os.environ, "TATSU_GRUB_SALIDA": str(SALIDA)})
    if r.returncode != 0:
        sys.exit(f"No se pudo armar el tema:\n{r.stdout}{r.stderr}")


def leer(ruta):
    """Lee un archivo; si es solo de root (como grub.cfg) lo lee con sudo."""
    try:
        return Path(ruta).read_text(errors="replace")
    except PermissionError:
        return sudo("cat", str(ruta), captura=True).stdout


def ruta_cfg():
    for p in ("/boot/grub/grub.cfg", "/boot/grub2/grub.cfg"):
        try:
            if Path(p).exists():
                return Path(p)
        except PermissionError:
            pass
        if subprocess.run(["sudo", "test", "-f", p]).returncode == 0:
            return Path(p)
    sys.exit("No encuentro grub.cfg (¿está instalado GRUB en este sistema?).")


def comando_mkconfig():
    for c in ("grub-mkconfig", "grub2-mkconfig"):
        if shutil.which(c):
            return c
    sys.exit("No encuentro grub-mkconfig.")


def restaurar():
    if not RESPALDOS.exists():
        sys.exit("No hay respaldos de Ryu en este sistema.")
    ultimos = sorted(p for p in RESPALDOS.iterdir() if p.is_dir())
    if not ultimos:
        sys.exit("No hay respaldos de Ryu en este sistema.")
    r = ultimos[-1]
    print(f"Restaurando el respaldo {r.name} ...")
    sudo("cp", "-a", str(r / "default-grub"), str(DEFAULT_GRUB))
    sudo("cp", "-a", str(r / "grub.cfg"), str(ruta_cfg()))
    print("✓ Listo: /etc/default/grub y grub.cfg volvieron a como estaban.")


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--tema", choices=list(TEMAS))
    ap.add_argument("--nombre")
    ap.add_argument("--menu", choices=["mostrar", "oculto"])
    ap.add_argument("--espera", type=int)
    ap.add_argument("--aplicar", action="store_true")
    ap.add_argument("--simular", action="store_true")
    ap.add_argument("--restaurar", action="store_true")
    ap.add_argument("--sin-vista-previa", action="store_true")
    a = ap.parse_args()
    if a.restaurar:
        return restaurar()
    aplicar = a.aplicar and not a.simular

    print("\n=== GRUB de Tatsu · paso opcional ===")
    print("Modo:", "APLICAR (cambia el sistema)" if aplicar else "SIMULACIÓN (no cambia nada)")

    cfg_actual = ruta_cfg()
    texto_cfg = leer(cfg_actual)
    antes = titulos(texto_cfg)
    n_items = max(3, contar_entradas(texto_cfg))
    print(f"Entradas detectadas hoy en el menú: {n_items}")

    tema = a.tema
    if not tema:
        print("\nTemas disponibles:")
        for i, (k, v) in enumerate(TEMAS.items(), 1):
            print(f"  {i}. {k} — {v}")
        print("  0. No cambiar el GRUB")
        if not a.sin_vista_previa and PREVIEWS.exists() and shutil.which("xdg-open"):
            if preguntar("¿Abrir las vistas previas? (s/n) [s]: ", "s").lower().startswith("s"):
                for k in TEMAS:
                    if (PREVIEWS / f"{k}.png").exists():
                        subprocess.Popen(["xdg-open", str(PREVIEWS / f"{k}.png")],
                                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        op = preguntar("Elige un número: ")
        if op in ("", "0") or not op.isdigit() or not 1 <= int(op) <= len(TEMAS):
            return print("No se cambió nada.")
        tema = list(TEMAS)[int(op) - 1]

    nombre = a.nombre or preguntar(f"Nombre que saldrá en el título [{nombre_del_sistema()}]: ",
                                   nombre_del_sistema())
    menu = a.menu or ("mostrar" if preguntar("¿Mostrar el menú al arrancar? (s/n) [s]: ", "s")
                      .lower().startswith("s") else "oculto")
    espera = a.espera
    if espera is None:
        espera = 0 if menu == "oculto" else int(preguntar("Segundos de espera [5]: ", "5") or 5)

    print(f"\nTema: {tema} · título: {nombre} · menú: {menu} · espera: {espera} s")
    armar_tema(tema, nombre, n_items)
    print("✓ Tema armado en", SALIDA / tema)

    valores = {
        "GRUB_THEME": f'"/boot/grub/themes/{tema}/theme.txt"',
        "GRUB_TIMEOUT": str(espera if menu == "mostrar" else 1),
        "GRUB_TIMEOUT_STYLE": "menu" if menu == "mostrar" else "hidden",
    }
    original = leer(DEFAULT_GRUB)
    nuevo = editar_default(original, valores)
    if re.search(r"^\s*GRUB_TERMINAL(_OUTPUT)?=.*console", nuevo, flags=re.M):
        nuevo = re.sub(r"^(\s*GRUB_TERMINAL(_OUTPUT)?=.*console.*)$", r"# (Ryu) \1", nuevo, flags=re.M)
    if not re.search(r"^\s*GRUB_GFXMODE=", nuevo, flags=re.M):
        nuevo = editar_default(nuevo, {"GRUB_GFXMODE": "auto"})

    print("\nCambios en /etc/default/grub:")
    for l in nuevo.splitlines():
        if l not in original.splitlines():
            print("   +", l)

    if not aplicar:
        print("\n(Simulación) No se tocó el sistema. Para aplicar, repite con --aplicar.")
        return

    # 1) respaldo
    sello = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    resp = RESPALDOS / f"respaldo-{sello}"
    sudo("mkdir", "-p", str(resp))
    sudo("cp", "-a", str(DEFAULT_GRUB), str(resp / "default-grub"))
    sudo("cp", "-a", str(cfg_actual), str(resp / "grub.cfg"))
    if Path("/etc/grub.d/40_custom").exists():
        sudo("cp", "-a", "/etc/grub.d/40_custom", str(resp / "40_custom"))
    print(f"✓ Respaldo en {resp}  (para volver atrás: --restaurar)")

    def instalar_y_generar():
        destino = Path("/boot/grub/themes") / tema
        sudo("mkdir", "-p", "/boot/grub/themes")
        sudo("rm", "-rf", str(destino))
        sudo("cp", "-a", str(SALIDA / tema), str(destino))
        with tempfile.NamedTemporaryFile("w", delete=False) as f:
            f.write(nuevo)
        sudo("cp", f.name, str(DEFAULT_GRUB))
        os.unlink(f.name)
        sudo(comando_mkconfig(), "-o", str(cfg_actual))
        return leer(cfg_actual)

    cfg_nuevo = instalar_y_generar()
    real = max(3, contar_entradas(cfg_nuevo))
    if real != n_items:                                   # ajustar el tema al número real de entradas
        print(f"Las entradas cambiaron ({n_items} → {real}); se reajusta el tema.")
        armar_tema(tema, nombre, real)
        cfg_nuevo = instalar_y_generar()

    ok, msgs = verificar(cfg_nuevo, tema, antes)
    print("\nVerificación:")
    print("\n".join("  " + m for m in msgs))
    if ok:
        print("\n✓ Listo. Reinicia para ver el nuevo GRUB.")
    else:
        print("\n✗ Algo no cuadró. Para volver atrás: python3 ryu_grub_instalar.py --restaurar")


if __name__ == "__main__":
    main()
