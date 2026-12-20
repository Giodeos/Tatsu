# Monitor del sistema · skin Ryu (tarea 4.26)

Estetica de Ryu Shell para el Monitor del sistema de KDE (plasma-systemmonitor 6.8), pagina Resumen.

## Que contiene
- `org.ryu.ring/`: cara propia "Ryu Anillo" (copia modificada del piechart de KDE). Porcentaje grande en el centro y una sola linea "usado / total" en Memoria e Intercambio.
- `overview.page`: pagina Resumen. Usa Ryu Anillo en CPU, GPU, Memoria e Intercambio; nombres cortos en Discos (Sistema, Seagate, Datos).

## Instalacion (fish, con el Monitor del sistema cerrado)
    mkdir -p ~/.local/share/ksysguard/sensorfaces
    cp -r org.ryu.ring ~/.local/share/ksysguard/sensorfaces/
    cp overview.page ~/.local/share/plasma-systemmonitor/overview.page

## Notas
- La cara vive en ~/.local/share, asi las actualizaciones de KDE no la borran.
- overview.page lleva los UUID de los discos de este equipo (disk/<uuid>/used). En otro equipo hay que cambiarlos. Los UUID de discos NTFS van en minusculas (ver con: kstatsviewer --list | grep disk/).
- Etiquetas de sensores: grupo [Face-...][SensorLabels] dentro de overview.page.
- Los colores de las graficas son fijos (lila, verde, amarillo, rosa); no siguen a matugen.
