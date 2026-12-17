import QtQuick

import org.kde.kirigami as Kirigami
import org.kde.ksysguard.sensors as Sensors

// One vertical bar per logical CPU core.
Item {
    id: root

    property int count
    property color color

    Row {
        id: bars
        anchors.fill: parent
        spacing: 4

        Repeater {
            model: root.count

            Rectangle {
                id: track
                required property int index

                width: (bars.width - bars.spacing * (root.count - 1)) / root.count
                height: bars.height
                color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.14)

                Sensors.Sensor { id: usage; sensorId: "cpu/cpu" + track.index + "/usage" }

                Rectangle {
                    property real shown: Number(usage.value) || 0
                    Behavior on shown { NumberAnimation { duration: 500 } }

                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: parent.height * Math.max(0, Math.min(100, shown)) / 100
                    color: root.color
                }
            }
        }
    }
}
