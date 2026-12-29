import QtQuick
import qs.theme
import qs.widgets

// Valor con la barra de nivel de la shell.
// Por defecto es un porcentaje 0–100 ("N %"). Con from/to/unit sirve para
// medidas (p. ej. from 32, to 64, unit " px"): percent pasa a ser el valor real.
// Teclado: una sola parada de Tab. ◀ ▶ bajan o suben el valor (keyStep unidades,
// se aplica al borrador de inmediato). ▲ ▼ y Tab los maneja SettingsWindow.
Item {
    id: root

    property string title: ""
    property int percent: 0           // valor actual, en las unidades de from..to
    property int from: 0
    property int to: 100
    property string unit: " %"
    property string valueText: ""     // si se indica, reemplaza el "N unidad"
    // cuánto cambia el valor con ◀ ▶ (4 puntos en porcentaje; 1 unidad en medidas)
    property int keyStep: (from === 0 && to === 100) ? 4 : 1
    // Entra en la navegación por teclado del panel
    property bool kbNav: true
    signal picked(int value)

    width: parent ? parent.width : 500
    implicitHeight: 34

    Keys.onLeftPressed: root.picked(Math.max(root.from, root.percent - root.keyStep))
    Keys.onRightPressed: root.picked(Math.min(root.to, root.percent + root.keyStep))

    RyuText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.title
        color: Theme.surfaceText
        size: Theme.font.md
    }

    RyuLevelBar {
        id: bar
        x: 170
        width: root.width - x - 60
        anchors.verticalCenter: parent.verticalCenter
        value: (root.percent - root.from) / (root.to - root.from)
        wheelEnabled: true
        calm: true
        onDragged: v => root.picked(root.from + Math.round(v * (root.to - root.from)))
        onCommitted: v => {
            root.forceActiveFocus();
            root.picked(root.from + Math.round(v * (root.to - root.from)));
        }
    }

    // Anillo de foco (teclado)
    Rectangle {
        anchors.fill: bar
        anchors.margins: -6
        radius: Theme.radius.md
        color: "transparent"
        border.width: 2
        border.color: Theme.surfaceText
        visible: root.activeFocus
    }

    RyuText {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: root.valueText !== "" ? root.valueText : Math.round(root.from + bar.shownValue * (root.to - root.from)) + root.unit
        color: Theme.surfaceVariantText
        size: Theme.font.sm
    }
}
