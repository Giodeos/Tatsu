import QtQuick
import qs.theme

// ============================================================
//  Tatsu · Cápsula (isla)
//  Fondo glass con borde de color que crece con su contenido.
//  La usan Shima (redonda) y Tama (esquinas 12 px).
//  Uso:  Island { vertical: …; round: true; MiContenido {} }
// ============================================================

Rectangle {
    id: root

    property bool vertical: false
    property bool round: true
    property int padding: Theme.spacing.lg
    default property Item content

    readonly property int thickness: Theme.size.barHeight
    readonly property int contentWidth: root.content ? root.content.implicitWidth : 0
    readonly property int contentHeight: root.content ? root.content.implicitHeight : 0

    implicitWidth: root.vertical ? root.thickness : Math.max(root.thickness, root.contentWidth + root.padding * 2)
    implicitHeight: root.vertical ? Math.max(root.thickness, root.contentHeight + root.padding * 2) : root.thickness

    radius: root.round ? Theme.radius.full : Theme.radius.lg
    color: Theme.barBackground
    border.width: Theme.borderWidth
    border.color: Theme.barBorder

    onContentChanged: {
        if (root.content) {
            root.content.parent = root;
            root.content.anchors.centerIn = root;
        }
    }
}
