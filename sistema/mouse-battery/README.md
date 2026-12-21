# Batería del mouse ATTACK SHARK X3 (Ryu 4.6)

Tatsu lee la batería del mouse **solo escuchando** el dongle 2.4G
(`1d57:fa60`, interfaz del fabricante `in02`). Nunca le escribe nada al
mouse: las escrituras HID a ciegas lo desconfiguraron una vez.

## Instalar (también en cada reinstalación)

Sin esta regla, la pestaña Sistema mostrará «SIN PERMISO».

```fish
sudo cp ~/Tatsu/sistema/mouse-battery/70-ryu-mouse-battery.rules /etc/udev/rules.d/
sudo udevadm control --reload-rules; and sudo udevadm trigger --subsystem-match=hidraw
```

La regla da permiso de lectura **solo** a la interfaz de batería del
dongle, no a la de teclado ni a la de mouse (así ningún programa puede
leer lo que se teclea).

## Comprobar

```fish
python3 ~/Tatsu/sistema/mouse-battery/ryu-mouse-battery.py
```

Debe mostrar `level 100 0` (nivel y si está cargando). Con el cable
USB-C conectado muestra `charging`. Salir con Ctrl+C.

## Qué manda el dongle

Cada ~2 s, el reporte `03 VV 40 ST NN`:

- `VV` = variante: `10` en este X3 → `NN` va de 0 a 10 (pasos de 10 %);
  `E5` en otros Attack Shark → `NN` va de 0 a 100.
- `ST` = `01` en batería, `03` cargando.
- Las tramas `03 VV 01 00 00` son cortes del enlace y se ignoran.

Con el cable conectado, el mouse pasa a modo cableado (`1d57:fa61`) y el
dongle se calla: Tatsu lo muestra como «cargando».

## Archivos

- `ryu-mouse-battery.py` — lector (lo lanza `services/MouseBattery.qml`).
- `70-ryu-mouse-battery.rules` — regla udev.