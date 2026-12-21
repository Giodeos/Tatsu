import QtQuick
import qs.theme

// Texto unico de Tatsu.
// Aqui vive lo comun a todos los textos: familia, tamano, grosor, cursiva
// y espaciado. Los ajustes de la seccion Textos (Theme.font.text*) se
// aplican aqui, encima de lo que fija cada widget.
//   size   = tamano base del widget (px); se multiplica por la escala.
//   weight = grosor base del widget; la negrita sube un nivel.
//
// Ambito de vista previa: si algun ancestro tiene textScope: true, el texto
// lee de ese ancestro (scopeFamily, scopeScale, scopeBold, scopeItalic,
// scopeSpacing) en vez de Theme.font.text*. Asi la vista previa de Textos
// muestra el borrador sin tocar la shell real.
// Reloj, NumStyle, iconos y titulos de motivo NO usan este componente.
Text {
    id: root

    property real size: Theme.font.md
    property int weight: Theme.font.regular

    // Ancestro con textScope (null = shell real)
    property var scope: null

    font.family: root.scope ? root.scope.scopeFamily : Theme.font.ui
    font.pixelSize: Math.round(root.size * (root.scope ? root.scope.scopeScale : Theme.font.textScale))
    font.weight: (root.scope ? root.scope.scopeBold : Theme.font.textBold) ? root.bump(root.weight) : root.weight
    font.italic: root.scope ? root.scope.scopeItalic : Theme.font.textItalic
    font.letterSpacing: root.scope ? root.scope.scopeSpacing : Theme.font.textSpacing

    Component.onCompleted: {
        let p = root.parent;
        while (p) {
            if (p.textScope === true) {
                root.scope = p;
                break;
            }
            p = p.parent;
        }
    }

    // Negrita: sube un nivel de grosor (400 > 500 > 700 > 800 > 900)
    function bump(w) {
        if (w < 400) return 400;
        if (w < 500) return 500;
        if (w < 700) return 700;
        if (w < 800) return 800;
        return 900;
    }
}
