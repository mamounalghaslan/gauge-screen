import QtQuick

// The processor, on pages 1 and 2.
Row {
    id: row

    property real column
    readonly property color tint: "#00ff00"

    height: parent ? parent.height : 0

    component Gauge: Dial { width: row.column; height: row.height }

    Gauge { label: "CPU"; sensor: "cpu/all/usage"; color: row.tint; from: -5; to: 100 }
    Gauge { label: "CPU temp"; sensor: "cpu/all/averageTemperature"; kind: "celsius"; color: row.tint; from: 20; to: 80 }
}
