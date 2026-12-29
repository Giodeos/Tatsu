import QtQuick
import QtQuick.Layouts
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Tarjeta del clima (arriba de la columna derecha
//  del calendario)
//  · Fila de arriba: ícono animado, temperatura, columna de
//    texto (estado, mañana, pronóstico) centrada con el ícono,
//    y luna
//  · Fila de abajo (misma línea): sensación centrada bajo el
//    ícono y la temperatura; nombre de la fase bajo la luna
//  · Luna: foto real (NASA LRO, dominio público) en
//    assets/moon.png con la sombra de la fase dibujada encima.
//    Si la foto no carga, se dibuja plana.
//  · Fila de íconos: máxima/mínima, lluvia, humedad, viento, UV
//    con margen a los lados (statsMargin)
//  · Las animaciones solo corren con el panel visible.
//    Para apagarlas: animated: false
//  · Transparencia del fondo: cardOpacity (0 a 1)
//  Uso:  WeatherCard { width: parent.width }
// ============================================================

Item {
    id: root

    property int smallSize: 12
    property int listSize: 13
    property bool animated: true
    property real cardOpacity: 0.45
    property int statsMargin: 20      // margen a cada lado de la fila de íconos
    readonly property bool animate: animated && root.visible && !!Window.window && Window.window.visible

    height: card.height

    onVisibleChanged: if (visible) Weather.refreshIfStale()

    // ---------- Tipo de ícono según el código WMO ----------
    readonly property string kind: kindOf(Weather.code)

    function kindOf(c) {
        if (c === 0 || c === 1) return "clear";
        if (c === 2) return "partly";
        if (c === 3 || c === 45 || c === 48) return "cloud";
        if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82)) return "rain";
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "snow";
        if (c >= 95) return "storm";
        return "cloud";
    }

    // ---------- Piezas dibujadas ----------
    //  MoonDisc: con photo vacía se dibuja plana (lit/dark);
    //  con photo, se pinta la foto y encima la sombra (shade).
    component MoonDisc: Canvas {
        id: disc
        property real fraction: 0
        property color lit: Theme.primaryContainerText
        property color dark: Theme.alpha(Theme.surfaceText, 0.18)
        property url photo: ""
        property real shade: 0.70
        readonly property bool hasPhoto: photo != "" && isImageLoaded(photo)

        onFractionChanged: requestPaint()
        onLitChanged: requestPaint()
        onDarkChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPhotoChanged: if (photo != "") loadImage(photo)
        onImageLoaded: requestPaint()
        Component.onCompleted: {
            if (photo != "") loadImage(photo);
            requestPaint();
        }

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const r = Math.min(width, height) / 2 - 1;
            const cx = width / 2;
            const cy = height / 2;
            const f = fraction;
            const k = Math.cos(2 * Math.PI * f);
            const rx = r * Math.abs(k);
            const waxing = f < 0.5;
            const s = waxing ? (k > 0 ? 1 : -1) : (k > 0 ? -1 : 1);
            const steps = 40;

            // Línea que separa luz y sombra (de abajo hacia arriba)
            function terminator() {
                for (let i = 0; i <= steps; i++) {
                    const t = Math.PI / 2 - Math.PI * i / steps;
                    ctx.lineTo(cx + s * rx * Math.cos(t), cy + r * Math.sin(t));
                }
            }

            if (photo != "" && isImageLoaded(photo)) {
                // Foto recortada en círculo
                ctx.save();
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, 2 * Math.PI);
                ctx.clip();
                ctx.drawImage(photo, cx - r * 1.06, cy - r * 1.06, r * 2.12, r * 2.12);   // un poco más grande: oculta el borde negro de la foto

                // Sombra de la fase encima de la foto
                ctx.fillStyle = Qt.rgba(0, 0, 0, shade);
                ctx.beginPath();
                if (f < 0.015 || f > 0.985) {
                    ctx.arc(cx, cy, r, 0, 2 * Math.PI);          // luna nueva: toda en sombra
                } else {
                    ctx.arc(cx, cy, r, -Math.PI / 2, Math.PI / 2, waxing);
                    terminator();
                }
                ctx.closePath();
                ctx.fill();
                ctx.restore();
                return;
            }

            // Dibujo plano (sin foto)
            ctx.fillStyle = dark;
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, 2 * Math.PI);
            ctx.fill();

            if (f < 0.015 || f > 0.985) return;   // luna nueva: solo el disco oscuro

            ctx.fillStyle = lit;
            ctx.beginPath();
            ctx.arc(cx, cy, r, -Math.PI / 2, Math.PI / 2, !waxing);
            terminator();
            ctx.closePath();
            ctx.fill();
        }
    }

    component CloudShape: Item {
        property color tone: Theme.surfaceVariantText
        width: 40
        height: 24
        Rectangle { x: 2;  y: 10; width: 36; height: 14; radius: 7;   color: parent.tone }
        Rectangle { x: 7;  y: 4;  width: 15; height: 15; radius: 7.5; color: parent.tone }
        Rectangle { x: 17; y: 0;  width: 20; height: 20; radius: 10;  color: parent.tone }
    }

    component Bolt: Canvas {
        width: 14
        height: 20
        Component.onCompleted: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.fillStyle = "#F5B93A";
            ctx.beginPath();
            ctx.moveTo(9, 0);
            ctx.lineTo(0, 11);
            ctx.lineTo(6, 11);
            ctx.lineTo(4, 20);
            ctx.lineTo(14, 7);
            ctx.lineTo(8, 7);
            ctx.closePath();
            ctx.fill();
        }
    }

    // Dato con ícono (sin texto de etiqueta)
    component Stat: Row {
        property string icon: ""
        property string value: ""
        property int fs: 12
        spacing: 5
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.icon
            font.family: Theme.font.icons
            font.pixelSize: parent.fs + 5
            color: Theme.primary
        }
        RyuText {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.value
            size: parent.fs
            weight: Theme.font.medium
            color: Theme.surfaceText
        }
    }

    // ---------- Tarjeta ----------
    Rectangle {
        id: card
        width: root.width
        height: col.implicitHeight + 24
        radius: 12
        color: Theme.alpha(Theme.surfaceContainerHigh, root.cardOpacity)
        border.width: 1
        border.color: Theme.alpha(Theme.primary, 0.25)

        Column {
            id: col
            x: 14
            y: 12
            width: card.width - 28
            spacing: 10

            RyuText {
                text: "Clima · " + Weather.city
                size: root.smallSize + 1
                weight: Theme.font.bold
                color: Theme.surfaceVariantText
            }

            // ----- Fila principal -----
            //  Arriba (72 px): ícono · temperatura · estado/mañana/pronóstico · luna
            //  Abajo (misma línea): sensación (centrada) · fase (centrada)
            Item {
                id: mainRow
                width: parent.width
                height: feelsText.y + feelsText.height

                // Ícono del tiempo (dibujado a 56 px y agrandado)
                Item {
                    id: wIcon
                    x: 4
                    y: 0
                    width: 72
                    height: 72

                    Item {
                        width: 56
                        height: 56
                        scale: 72 / 56
                        transformOrigin: Item.TopLeft

                        // Sol (de día, despejado o parcialmente nublado)
                        Item {
                            id: sun
                            visible: (root.kind === "clear" || root.kind === "partly") && Weather.isDay
                            width: 56
                            height: 56
                            scale: root.kind === "partly" ? 0.7 : 1
                            x: root.kind === "partly" ? -9 : 0
                            y: root.kind === "partly" ? -9 : 0

                            Item {
                                id: rays
                                anchors.fill: parent
                                RotationAnimator on rotation {
                                    from: 0
                                    to: 360
                                    duration: 24000
                                    loops: Animation.Infinite
                                    running: root.animate && sun.visible
                                }
                                Repeater {
                                    model: 8
                                    Item {
                                        anchors.fill: parent
                                        rotation: index * 45
                                        Rectangle {
                                            x: 26.5
                                            y: 3
                                            width: 3
                                            height: 9
                                            radius: 1.5
                                            color: "#F5B93A"
                                        }
                                    }
                                }
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: 22
                                height: 22
                                radius: 11
                                color: "#F5B93A"
                            }
                        }

                        // Luna (de noche, despejado o parcialmente nublado)
                        MoonDisc {
                            visible: (root.kind === "clear" || root.kind === "partly") && !Weather.isDay
                            width: 34
                            height: 34
                            x: root.kind === "partly" ? 0 : 11
                            y: root.kind === "partly" ? 0 : 11
                            fraction: 0.2
                        }

                        // Nube
                        CloudShape {
                            id: cloud
                            visible: root.kind !== "clear"
                            scale: 1.2
                            x: 8
                            y: (root.kind === "rain" || root.kind === "storm" || root.kind === "snow") ? 8
                            : (root.kind === "partly" ? 24 : 16)

                            SequentialAnimation on x {
                                loops: Animation.Infinite
                                running: root.animate && cloud.visible
                                NumberAnimation { from: 6;  to: 12; duration: 3000; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 12; to: 6;  duration: 3000; easing.type: Easing.InOutSine }
                            }
                        }

                        // Gotas de lluvia
                        Repeater {
                            model: 3
                            Rectangle {
                                id: drop
                                visible: root.kind === "rain"
                                x: 14 + index * 11
                                y: 34
                                width: 3
                                height: 8
                                radius: 1.5
                                color: "#5AA9F0"
                                opacity: Math.max(0, 1 - (y - 34) / 16)

                                SequentialAnimation on y {
                                    loops: Animation.Infinite
                                    running: root.animate && drop.visible
                                    PauseAnimation { duration: index * 400 }
                                    NumberAnimation { from: 34; to: 50; duration: 1000 }
                                }
                            }
                        }

                        // Copos de nieve
                        Repeater {
                            model: 3
                            Rectangle {
                                id: flake
                                visible: root.kind === "snow"
                                x: 15 + index * 11
                                y: 34
                                width: 4
                                height: 4
                                radius: 2
                                color: "#E8F1FF"
                                opacity: Math.max(0, 1 - (y - 34) / 16)

                                SequentialAnimation on y {
                                    loops: Animation.Infinite
                                    running: root.animate && flake.visible
                                    PauseAnimation { duration: index * 700 }
                                    NumberAnimation { from: 34; to: 50; duration: 2400 }
                                }
                            }
                        }

                        // Rayo
                        Bolt {
                            id: bolt
                            visible: root.kind === "storm"
                            x: 22
                            y: 32

                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                running: root.animate && bolt.visible
                                NumberAnimation { from: 0.2; to: 1;   duration: 150 }
                                PauseAnimation { duration: 2600 }
                                NumberAnimation { from: 1;   to: 0.2; duration: 300 }
                            }
                        }
                    }
                }

                // Temperatura grande (centrada con el ícono)
                Text {
                    id: tempText
                    anchors.left: wIcon.right
                    anchors.leftMargin: 10
                    y: (72 - height) / 2
                    text: Weather.loaded ? Weather.temp + "°" : "--°"
                    font.family: Theme.font.clock
                    font.pixelSize: 42
                    font.weight: Theme.font.medium
                    font.features: { "tnum": 1 }
                    color: Theme.surfaceText
                }

                // Estado, mañana y pronóstico (centrados con el ícono)
                Column {
                    id: infoTop
                    anchors.left: tempText.right
                    anchors.leftMargin: 12
                    anchors.right: moonBox.left
                    anchors.rightMargin: 8
                    y: (72 - height) / 2
                    spacing: 2

                    RyuText {
                        width: parent.width
                        elide: Text.ElideRight
                        text: Weather.loaded ? Weather.description : "Cargando…"
                        size: root.listSize
                        weight: Theme.font.medium
                        color: Theme.surfaceText
                    }
                    RyuText {
                        width: parent.width
                        elide: Text.ElideRight
                        visible: Weather.loaded
                        text: "Mañana · " + Weather.tomorrowDescription
                        size: root.smallSize
                        color: Theme.surfaceVariantText
                    }
                    RyuText {
                        width: parent.width
                        elide: Text.ElideRight
                        visible: Weather.loaded
                        text: Weather.tomorrowMax + "° / " + Weather.tomorrowMin + "° · lluvia " + Weather.tomorrowRain + "\u2009\u2009%"
                        size: root.smallSize
                        weight: Theme.font.medium
                        color: Theme.surfaceText
                    }
                }

                // Luna de hoy (foto real con la sombra de la fase) y su nombre debajo
                Item {
                    id: moonBox
                    width: 80
                    height: mainRow.height
                    anchors.right: parent.right

                    MoonDisc {
                        width: 70
                        height: 70
                        x: (parent.width - width) / 2
                        y: (72 - height) / 2
                        fraction: Moon.fraction
                        photo: Qt.resolvedUrl("../assets/moon.png")
                    }
                    RyuText {
                        x: 0
                        y: feelsText.y
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: Moon.name
                        size: root.smallSize
                        color: Theme.surfaceVariantText
                    }
                }

                // Sensación, centrada bajo el ícono y la temperatura
                RyuText {
                    id: feelsText
                    x: 0
                    y: 80
                    width: tempText.x + tempText.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    visible: Weather.loaded
                    text: "Sensación " + Weather.feelsLike + "°"
                    size: root.smallSize
                    color: Theme.surfaceVariantText
                }
            }

            // Línea divisoria (ancho completo)
            Rectangle {
                width: parent.width
                height: 1
                color: Theme.alpha(Theme.primary, 0.2)
                visible: Weather.loaded
            }

            // ----- Datos de hoy: una sola fila de íconos, con margen a los lados -----
            RowLayout {
                x: root.statsMargin
                width: parent.width - root.statsMargin * 2
                spacing: 0
                visible: Weather.loaded

                Stat {
                    fs: root.smallSize
                    icon: String.fromCodePoint(0xF050F)      // termómetro
                    value: Weather.maxToday + "° / " + Weather.minToday + "°"
                }
                Item { Layout.fillWidth: true }
                Stat {
                    fs: root.smallSize
                    icon: String.fromCodePoint(0xF054A)      // sombrilla: probabilidad de lluvia
                    value: Weather.rainChance + "\u2009\u2009%"
                }
                Item { Layout.fillWidth: true }
                Stat {
                    fs: root.smallSize
                    icon: String.fromCodePoint(0xF058C)      // gota: humedad
                    value: Weather.humidity + "\u2009\u2009%"
                }
                Item { Layout.fillWidth: true }
                Stat {
                    fs: root.smallSize
                    icon: String.fromCodePoint(0xF059D)      // viento
                    value: Weather.wind + " km/h"
                }
                Item { Layout.fillWidth: true }
                Stat {
                    fs: root.smallSize
                    icon: String.fromCodePoint(0xF05A8)      // sol: índice UV
                    value: String(Weather.uvMax)
                }
            }

            // ----- Aviso si falla la descarga -----
            RyuText {
                visible: Weather.error !== ""
                width: parent.width
                elide: Text.ElideRight
                text: Weather.loaded ? "Sin actualizar · datos anteriores" : Weather.error
                size: root.smallSize
                color: Theme.error
            }
        }
    }
}
