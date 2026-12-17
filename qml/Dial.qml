import QtQuick

import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors
import org.kde.quickcharts as Charts

import "format.js" as Format

// One ring gauge: value and unit in the middle, name underneath.
// An optional second sensor continues the ring where the first one ends.
Item {
    id: dial

    property string label
    property string sensor
    property string secondSensor
    property string kind: "percent"
    property color color
    property color secondColor: Qt.lighter(color, 1.5)
    property real from: 0
    // Leave at 0 to use the sensor's own maximum (total memory, for example).
    property real to: 0

    readonly property bool paired: secondSensor !== ""
    readonly property var first: Format.format(kind, firstSensor.value)
    readonly property var second: Format.format(kind, otherSensor.value)

    // Sensors update every 500 ms; each move spans that whole interval, so the
    // ring is always gliding and one move ends as the next reading arrives.
    property real shown: Number(firstSensor.value) || 0
    property real secondShown: Number(otherSensor.value) || 0
    Behavior on shown { NumberAnimation { duration: 500 } }
    Behavior on secondShown { NumberAnimation { duration: 500 } }

    Sensors.Sensor { id: firstSensor; sensorId: dial.sensor }
    Sensors.Sensor { id: otherSensor; sensorId: dial.secondSensor; enabled: dial.paired }

    Charts.PieChart {
        id: ring
        width: Math.min(parent.width, parent.height - name.height - 4)
        height: width
        anchors.horizontalCenter: parent.horizontalCenter

        thickness: 11
        smoothEnds: true
        fromAngle: -180
        toAngle: 180
        backgroundColor: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.14)

        range {
            from: dial.from
            to: dial.to > dial.from ? dial.to : Math.max(firstSensor.maximum, dial.from + 1)
            automatic: false
        }
        valueSources: Charts.ArraySource {
            array: dial.paired ? [dial.shown, dial.secondShown] : [dial.shown]
        }
        colorSource: Charts.ArraySource {
            array: dial.paired ? [dial.color, dial.secondColor] : [dial.color]
        }
    }

    Column {
        visible: !dial.paired
        anchors.centerIn: ring
        spacing: -4

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: dial.first.number
            color: Kirigami.Theme.textColor
            font { family: Kirigami.Theme.defaultFont.family; pixelSize: text.length > 3 ? 30 : 36; bold: true }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: dial.first.unit
            color: Kirigami.Theme.textColor
            font { family: Kirigami.Theme.defaultFont.family; pixelSize: 16 }
        }
    }

    Column {
        visible: dial.paired
        anchors.centerIn: ring
        spacing: -2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↓" + dial.first.number
            color: dial.color
            font { family: Kirigami.Theme.defaultFont.family; pixelSize: 23; bold: true }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "↑" + dial.second.number
            color: dial.secondColor
            font { family: Kirigami.Theme.defaultFont.family; pixelSize: 23; bold: true }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            // The two directions can be in different units; name both when they are.
            text: dial.first.unit === dial.second.unit ? dial.first.unit : dial.first.unit + " " + dial.second.unit
            color: Kirigami.Theme.textColor
            font { family: Kirigami.Theme.defaultFont.family; pixelSize: dial.first.unit === dial.second.unit ? 14 : 10 }
        }
    }

    Text {
        id: name
        anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
        text: dial.label
        color: Kirigami.Theme.textColor
        font { family: Kirigami.Theme.defaultFont.family; pixelSize: 18 }
    }
}
