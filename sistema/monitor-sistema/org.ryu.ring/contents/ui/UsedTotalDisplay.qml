import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import org.kde.kirigami as Kirigami

import org.kde.ksysguard.sensors as Sensors

Item {
    id: root

    property alias usedSensor: usedSensorObject.sensorId
    property alias totalSensor: totalSensorObject.sensorId

    property int updateRateLimit
    property real contentMargin: 10

    readonly property bool hasTotal: totalSensor.length > 0 && totalSensorObject.value > 0
    readonly property real percent: hasTotal ? usedSensorObject.value / totalSensorObject.value * 100 : 0

    readonly property string bigText: {
        if (!usedSensor) {
            return ""
        }
        if (hasTotal) {
            return Number(percent).toLocaleString(Qt.locale(), "f", percent < 10 ? 1 : 0) + " %"
        }
        return usedSensorObject.formattedValue
    }

    readonly property string smallText: {
        if (!hasTotal) {
            return ""
        }
        var u = usedSensorObject.formattedValue
        var t = totalSensorObject.formattedValue
        var uu = u.substring(u.lastIndexOf(" ") + 1)
        var tu = t.substring(t.lastIndexOf(" ") + 1)
        if (uu === tu) {
            u = u.substring(0, u.lastIndexOf(" "))
        }
        return u + " / " + t
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: root.contentMargin * 1.5
        spacing: 0

        Item { Layout.fillWidth: true; Layout.fillHeight: true }

        Label {
            Layout.fillWidth: true
            text: root.bigText
            horizontalAlignment: Text.AlignHCenter
            font.bold: true
            font.pointSize: Math.max(Kirigami.Theme.defaultFont.pointSize, root.width * 0.16)
            fontSizeMode: Text.HorizontalFit
            minimumPointSize: Kirigami.Theme.smallFont.pointSize
        }

        Label {
            Layout.fillWidth: true
            text: root.smallText
            visible: text.length > 0 && root.height > Kirigami.Units.gridUnit * 5
            horizontalAlignment: Text.AlignHCenter
            font: Kirigami.Theme.smallFont
            opacity: 0.75
            elide: Text.ElideRight
        }

        Item { Layout.fillWidth: true; Layout.fillHeight: true }
    }

    Sensors.Sensor {
        id: usedSensorObject
        updateRateLimit: root.updateRateLimit
    }

    Sensors.Sensor {
        id: totalSensorObject
        updateRateLimit: root.updateRateLimit
    }
}
