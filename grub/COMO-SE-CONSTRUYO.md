# GRUB de Tatsu · cómo se construyó (tarea 4.33)

Rediseño del GRUB como paso OPCIONAL del instalador, con 5 temas elegibles.
Iniciada el 17/12/2026 (6:08 p. m., Colombia).

## 1. Qué hay en `~/Tatsu/grub/`

| Ruta | Para qué sirve |
|---|---|
| `ryu_grub.py` | Fábrica de temas. `armar`, `ver`, `todo`, `nombre`, `capturas` |
| `ryu_grub_instalar.py` | Paso del instalador: elegir tema, respaldo, instalar, verificar, restaurar |
| `themes/Ryu_Grub_01..05` | Temas generados (theme.txt, fondo, pixmaps, fuentes .pf2, íconos) |
| `previews/Ryu_Grub_0N.png` | Vista previa real (QEMU) de cada tema, para mostrar en el instalador |
| `fuentes/` | Press Start 2P (SIL OFL) usada por Arcade + su licencia |
| `themes/ryu-actual/` | Copia del tema del disco principal (origen de `icons/` y `terminus-18.pf2`) |
| `referencia-principal/` | Copia de `/etc/default/grub` y `40_custom` del disco principal |

Los temas NO se editan a mano: se regeneran con `ryu_grub.py` (cualquier ajuste de diseño va en el código).

## 2. Los 5 temas

Resolución de diseño 2560x1440; todo en píxeles y convertido a porcentajes (el tema escala solo a otras resoluciones).

1. **Ryu_Grub_01 · Ryū.** Imagen del dragón + tarjeta de vidrio con borde cian; el título va horneado en el PNG; barra de selección cian. Ajustes aprobados: tarjeta subida y ensanchada, atajos separados del menú.
2. **Ryu_Grub_02 · Nagare.** Dragón a pantalla completa, sin tarjeta. Sombra suave detrás del menú (en vez de transparencia, que GRUB no tiene). Menú centrado, gris sin seleccionar y blanco al seleccionar. Título blanco con sombra negra (violeta descartado por poco contraste) entre los colmillos, centrado en el eje del dragón (x≈1315, no 1280). Atajos a la altura de las puntas de los colmillos.
3. **Ryu_Grub_03 · Shima 島.** Dragón a la izquierda, columna de "islas" a la derecha (título, menú, atajos). Menú 80 px más angosto que título y atajos, y el mismo aire arriba y abajo del menú. Crece parejo si hay más entradas.
4. **Ryu_Grub_04 · Arcade.** Sin imagen: marco azul doble a pantalla completa, y al centro una caja de doble línea con puerta rosa (idea del corral del arcade) con el título arriba y el menú abajo. Laberinto de diseño propio y simétrico con puntos sobre una rejilla de 40 px (así nunca se montan en los cruces). Atajos: teclas en blanco, descripciones en amarillo. No se dibujan personajes con derechos de autor (solo paleta y elementos genéricos).
5. **Ryu_Grub_05 · Obsidiana.** Minimalista: fondo negro azulado, logo dentro de un hexágono con borde cian, título, menú y atajos centrados. El PNG del logo es transparente: el interior del hexágono es oscuro (un primer intento lo rellenó de blanco por error).

## 3. Reglas de GRUB aprendidas (importantes para mantener los temas)

- Los porcentajes del `theme.txt` deben ser enteros. Para precisión se usa la forma `N%-M` (función `pct`).
- Las fuentes son `.pf2` generadas con `grub-mkfont` (`-b` para negrita).
- No hay transparencia real ni desenfoque: el "vidrio" va horneado en el fondo. Los pixmaps de selección SÍ admiten transparencia.
- Pixmaps de 3 partes `<prefijo>_w/_c/_e.png` funcionan si la altura de la imagen = `item_height`.
- GRUB dibuja primero el ÚLTIMO componente del `theme.txt`: la sombra de un texto debe ir DESPUÉS del texto.
- `boot_menu`: `item_padding` encoge la lista por ese valor en los 4 lados → se usa `item_padding = 0`. Entradas visibles = (alto + espacio − 2·padding)/(alto_item + espacio); alto del menú = N·paso − espacio + 2.
- El texto de un label se apoya en `top + ASCENT` de la fuente; `tope_centrado()` lee el ASCENT del `.pf2` y centra el texto en vertical.
- Press Start 2P solo se ve nítida en múltiplos de 8 px (16, 24, 32, 64…). Ocupa 1 em por letra (monoespaciada): permite dos labels superpuestos de distinto color alineados por espacios.
- Sin una fuente base (`unicode`) GRUB puede escoger la última fuente cargada (enorme) para la terminal y el tema cae a menú de texto ("glyphs too large"). En instalaciones reales `00_header` carga `unicode` primero; en la vista previa se fija `gfxterm_font`.
- Los comentarios `#` dentro de bloques del `theme.txt` son válidos.
- El número de entradas lo decide `grub-mkconfig`, no el tema: el tema se arma con `--items N` (N real) y crece/decrece parejo.

## 4. Vista previa sin riesgo

`ryu_grub.py ver <tema>` crea un ISO con `grub-mkrescue` en `/tmp/ryu-grub-preview` y lo abre en QEMU + OVMF: no toca ningún disco. Guarda un log serial de los errores del tema. `ryu_grub.py capturas` hace lo mismo sin ventana y guarda `previews/*.png` (screendump de QEMU).

## 5. Instalador (`ryu_grub_instalar.py`)

Corre como usuario normal; pide `sudo` solo cuando hace falta (grub.cfg es de root). **Por defecto solo simula**; `--aplicar` cambia el sistema.

1. Lee el `grub.cfg` actual y cuenta las entradas de primer nivel (`menuentry` y `submenu`) y sus títulos.
2. Muestra los 5 temas (y puede abrir las vistas previas) o usa `--tema`.
3. Pregunta el nombre del título (por defecto, el `NAME` de `/etc/os-release`), si mostrar el menú y los segundos de espera.
4. Arma el tema con `--nombre` y `--items`.
5. Respalda `/etc/default/grub`, `grub.cfg` y `40_custom` en `/var/lib/ryu-grub/respaldo-<fecha>`.
6. Copia el tema a `/boot/grub/themes/<tema>`, escribe `GRUB_THEME`, `GRUB_TIMEOUT`, `GRUB_TIMEOUT_STYLE` (y comenta `GRUB_TERMINAL*=console` si lo hubiera), y ejecuta `grub-mkconfig`.
7. Si el número real de entradas cambió, rearma el tema y regenera una vez más.
8. Verifica: `grub.cfg` apunta al tema, hay `loadfont` de las fuentes del tema y no se perdió ninguna entrada anterior.
9. `--restaurar` devuelve `/etc/default/grub` y `grub.cfg` al último respaldo.

Menú oculto: `--menu oculto` deja `GRUB_TIMEOUT_STYLE=hidden`.

### Qué es automático en una reinstalación
- Las entradas (CachyOS, Opciones avanzadas, snapshots con `grub-btrfs`, UEFI Firmware Settings, otros sistemas si `os-prober` está activo) las detecta `grub-mkconfig`.
- La entrada manual `RyuOS (KDE)` (en `40_custom`, solo para el montaje de dos GRUB) NO es automática; el instalador no la crea.

## 6. Pruebas realizadas

- Vista previa en QEMU de los 5 temas (aprobados por Giodeos el 17/12/2026).
- Instalación real de Ryu_Grub_05 en el disco de pruebas `sda` (GRUB secundario, encadenado desde el NVMe con `RyuOS (KDE)`): verificación OK (tema, 5 fuentes, sin entradas perdidas) y comprobado al reiniciar.
- Plan de recuperación: el GRUB del NVMe (primero en `BootOrder`) no se toca; desde allí siempre se puede arrancar y ejecutar `--restaurar`.

## 7. Pendiente / ideas

- Integrar `ryu_grub_instalar.py` como paso opcional del instalador de Tatsu (con las imágenes de `previews/`).
- Ofrecer crear la entrada `RyuOS (KDE)` solo si hay doble GRUB.
- Probar el aplicado en el GRUB del NVMe cuando se reinstale.
