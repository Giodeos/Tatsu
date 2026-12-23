# Código de terceros en Tatsu

## Dock (modules/dock/)

- Proyecto original: ekremx25/quickshell
- Autor: ekremx25
- URL: https://github.com/ekremx25/quickshell
- Licencia: MIT (copia en modules/dock/LICENSE-ekremx25)
- Aviso de autor: Copyright (c) 2026 ekremx25
- Versión usada como base: commit 8aa20c0 (9 de diciembre de 2026)
- Archivos de origen: Modules/bar/Dock/ del repositorio original

Tatsu parte de ese dock y lo modifica: lee las ventanas desde KWin en lugar de Hyprland o Niri, usa el tema, los textos y los ajustes de Tatsu, y agrega el estilo de hexágonos. Los archivos que vienen del original conservan su estructura y se indican en el encabezado de cada uno.

## Complementos incluidos sin cambios (terceros/)

El instalador copia estos complementos tal como se publicaron, para instalarlos sin internet. No están en los repositorios de CachyOS.

### Burn-My-Windows: efectos Hexagon, Fire e Incinerate (terceros/kwin-effects/)

- Autores: Simon Schneegans, Martin Flöser, Vlad Zahorodnii
- URL: https://github.com/Schneegans/Burn-My-Windows
- Licencia: GPL-3.0-or-later (copia en terceros/kwin-effects/LICENSE-Burn-My-Windows)
- Versión: 1.0 (kwin6_effect_hexagon, kwin6_effect_fire, kwin6_effect_incinerate)

### Krohnkite (terceros/kwin-scripts/krohnkite/)

- Autor original: Eon S. Jeon; versión mantenida por anametologin
- URL: https://codeberg.org/anametologin/Krohnkite
- Licencia: MIT (texto abajo)
- Versión: 0.9.11.0, con dos cambios de Tatsu: la ventana flotante respeta los espacios del mosaico y las apps que se abren maximizadas entran al mosaico

```
MIT License

Copyright (c) Eon S. Jeon and Krohnkite contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### Smart Video Wallpaper Reborn (terceros/plasma-wallpapers/)

- Autores: Luis Bocanegra, Rog131, adhe
- URL: https://github.com/luisbocanegra/plasma-smart-video-wallpaper-reborn
- Licencia: GPL-2.0-or-later (copia en terceros/plasma-wallpapers/LICENSE-smart-video-wallpaper-reborn)
- Versión: 2.17.0
- Único cambio de Tatsu: en `contents/ui/tools/gdbus_get_signal.sh`, `gdbus monitor` se lanza con `exec setpriv --pdeathsig TERM` para que no queden procesos huérfanos (ver la tarea de la caída de D-Bus del 05/12/2026).
