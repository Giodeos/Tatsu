import QtQuick
import qs.theme

// ============================================================
//  Tatsu · Contenido del menú del sistema (Ryūketsu)
//  Carga la página de la pestaña actual. Cada página define
//  su propio alto; el panel se estira hasta ese alto.
//  Las páginas solo existen mientras el menú está visible
//  (opacity > 0): al cerrarlo se destruyen y dejan de medir.
//
//  pul → SistemaPage · vol → SonidoPage
//  bt  → BluetoothPage · net → RedPage
// ============================================================

Item {
    id: root

    property string current: "pul"
    property int contentWidth: 358

    readonly property bool live: root.opacity > 0

    readonly property var pages: ({
        pul: sistemaComp,
        vol: sonidoComp,
        bt: bluetoothComp,
        net: redComp
    })

    readonly property Item realPage: pageLoader.item

    implicitWidth: root.contentWidth
    implicitHeight: root.realPage ? root.realPage.implicitHeight : 200

    Loader {
        id: pageLoader
        width: root.contentWidth
        active: root.live && root.pages[root.current] !== undefined
        sourceComponent: root.pages[root.current] ?? null
    }

    Component {
        id: sistemaComp
        SistemaPage { width: root.contentWidth }
    }

    Component {
        id: sonidoComp
        SonidoPage { width: root.contentWidth }
    }

    Component {
        id: bluetoothComp
        BluetoothPage { width: root.contentWidth }
    }

    Component {
        id: redComp
        RedPage { width: root.contentWidth }
    }
}