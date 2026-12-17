import QtQuick

// Memory, on pages 1 and 2.
Row {
    id: row

    property real column
    readonly property color tint: "#3daee9"

    height: parent ? parent.height : 0

    component Gauge: Dial { width: row.column; height: row.height }

    Gauge { label: "Memory"; sensor: "memory/physical/used"; kind: "bytes"; color: row.tint }
    Gauge { label: "Swap"; sensor: "memory/swap/usedPercent"; color: row.tint; to: 100 }
    Gauge { label: "RAM 1 temp"; sensor: "lmsensors/spd5118-i2c-4-51/temp1"; kind: "celsius"; color: row.tint; from: 20; to: 80 }
    Gauge { label: "RAM 2 temp"; sensor: "lmsensors/spd5118-i2c-4-53/temp1"; kind: "celsius"; color: row.tint; from: 20; to: 80 }
}
