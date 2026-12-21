# Tatsu · Identidad visual (aprobada 2026-11-22)

## Color
- Paleta dinámica con matugen 4.2, esquema por defecto **vibrant**, siempre modo oscuro. Opciones: tonal-spot, expressive, fidelity, content.
- Matugen genera `~/.config/tatsu/colors.json`; la shell lo vigila y anima el cambio (400 ms).
- Paleta de respaldo "Obsidiana" (violeta #C77DFF / cian #22D3EE) si matugen falla.
- Contraste garantizado: el texto se corrige si el wallpaper es muy claro.
- Barra: fondo oscuro translúcido teñido con primary al 30 % (ajustable); borde e íconos del sistema en primary/secondary.
- Reloj: números en blanco casi neutro; ":", "a.m." y separador en primary. Opción: reloj completo en color.
- Capa fija Pac-Man: #FFD400, #FFB8FF, #00FFFF, #FFB852, #FF0000, comido #2121FF.

## Superficie
- Por defecto **Glass**: barra translúcida, borde 1 px, módulos sin fondo propio (como RyuBar).
- Opciones: Modern (sólido, borde 2 px), Transparent.

## Motivos
- **Ryu (por defecto)**: workspace activo = cabeza detallada del logo (vectorizada, mirando a la derecha, 26 px); workspaces detrás = escamas hexagonales; delante = llamas. Ocupado encendido, vacío en contorno. Sigue a matugen.
- Pac-Man (colores fijos) y Dragón/RPG: opciones.

## Tipografía
- Texto: Space Grotesk (opciones: Rubik, Inter, Outfit).
- Números del reloj: Outfit con ancho fijo (opciones: Space Grotesk, Rubik, Inter, JetBrains Mono).
- Íconos de la shell: Symbols Nerd Font.
- Títulos de motivo: Cinzel (Dragón), Press Start 2P (Pac-Man).
- Escala: 11 / 13 / 15 / 20 / 28 px. Pesos: 400 / 500 / 700.

## Reloj
- Por defecto estilo 2: `09:47 a.m.  Dom 22 Nov` (12 h, cero inicial, sufijo al 42 % al pie, "Dom" en minúscula, sin año).
- Clic: fecha larga con año ("Domingo, 22 de noviembre de 2026").
- Opciones: A, D (Pac-Man/Dragón), E1, E2, E3, E5, E6, F (barra vertical).
- Sufijos: a.m. / am / AM. Posición: al pie / arriba / apilado.
- Descartados: C, E4.

## Forma y movimiento
- Radios: 3 / 6 / 8 / 12 / 15 / 999 px.
- Bordes: 1 px (glass, transparent), 2 px (modern).
- Animaciones: 150 / 250 / 400 ms, curva OutCubic.
- Estados: hover 8 %, presionado 12 %, foco 16 % de primary.
- Espaciado: 4 / 8 / 12 / 16 / 24 px.

## Tamaños (se afinan al final)
- Barra: 45 px. Motivos: 26 px. Íconos del sistema y bandeja: 18 px.
- Paneles: 22 px. Lanzador y dock: 48 px.

## Blur y sombras
- Blur medio (KWin) en barra y flotantes; fuerte en el lanzador.
- Sombra suave solo en elementos flotantes; la barra no lleva sombra.
- Modo rendimiento (al jugar): blur, sombras y animaciones apagados.

## Otros
- Logo: dragón Ryu con círculo que sigue a matugen (lanzador, bloqueo, GitHub).
- Íconos de apps: los define KDE (Kora); Papirus como alternativa con color matugen.
- Escala por monitor (TV como segunda pantalla).
- Un solo `settings.json` con todas las opciones.
