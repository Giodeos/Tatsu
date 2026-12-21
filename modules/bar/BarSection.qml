import QtQuick
import qs.theme

// ============================================================
//  Tatsu · Grupo de módulos de la barra
//  Fila en barras horizontales, columna en las verticales.
//  Se oculta solo si está vacío (no deja huecos).
// ============================================================

Grid {
    id: root

    property bool vertical: false

    rows: root.vertical ? -1 : 1
    columns: root.vertical ? 1 : -1
    spacing: Theme.spacing.sm
    horizontalItemAlignment: Grid.AlignHCenter
    verticalItemAlignment: Grid.AlignVCenter
    visible: root.children.length > 0
}
