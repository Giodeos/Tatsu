# 🐉 Tatsu

Shell de escritorio propia hecha con [Quickshell](https://quickshell.org) sobre **KDE Plasma** en **CachyOS**.

Barra con varios diseños (Ryūketsu, Nagare, Shima, Tama), colores tomados del fondo con matugen, lanzador, selector de fondos (imágenes, videos y Wallpaper Engine), centro de notificaciones, calendario con clima, overview de escritorios, rueda de ajustes, Modo Gaming y más.

## Requisitos

- CachyOS (o Arch Linux) de 64 bits con **KDE Plasma**
- Conexión a internet
- Ejecutar el instalador desde la sesión de KDE, con tu usuario normal (no root)

## Instalación (un solo comando)

Abre una terminal (fish) y ejecuta:

```fish
git clone https://github.com/Giodeos/Tatsu ~/Tatsu; and fish ~/Tatsu/instalar.fish
```

Antes, si quieres, copia tus fondos en tu carpeta **Imágenes**: así podrás elegir uno para la pantalla de inicio de sesión durante la instalación.

El instalador primero hace todas las preguntas (tema de GRUB, pantalla de inicio de sesión, Heronite, MangoRyu, Wallpaper Engine, Spotify, Hibernar…) y después trabaja solo. Al final muestra un resumen con lo que salió bien, lo que falló y lo que te toca hacer a mano. Cierra sesión y vuelve a entrar para terminar.

Steam, Heroic y Chromium se instalan siempre. Nada se compila a mano.

Para repetir solo una parte: `fish ~/Tatsu/instalar.fish 06` (por ejemplo, solo los atajos). Registro completo: `~/.cache/tatsu/instalador.log`.

## Lo que se hace a mano

- Copiar tus fondos (Tatsu no incluye fondos).
- Iniciar sesión en Steam, Heroic o Heronite. Para Wallpaper Engine: activar Steam Play e instalarlo desde Steam (es de pago).
- Opcional: instalar un tema de íconos desde Preferencias del sistema y pegar tu dirección iCal de Google Calendar en el calendario de la barra.

## Atajos

**Super+K** muestra todos los atajos de Tatsu. Los principales: Super+Space (lanzador), Super+Ctrl+W (fondos), Super+Tab (overview), Super+S (rueda de ajustes), Super+X (apagado), Super+Ctrl+G (Modo Gaming).

## Licencia

[GPL-3.0](LICENSE) © Giodeos. Código de terceros incluido: ver [THIRD_PARTY.md](THIRD_PARTY.md).
