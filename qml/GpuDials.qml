import QtQuick

// The graphics card, on pages 1 and 2.
Row {
    id: row

    property real column
    readonly property color tint: "#ffaa00"

    height: parent ? parent.height : 0

    component Gauge: Dial { width: row.column; height: row.height }

    Gauge { label: "GPU"; sensor: "gpu/gpu0/usage"; color: row.tint; from: -5; to: 100 }
    Gauge { label: "GPU temp"; sensor: "gpu/gpu0/temperature"; kind: "celsius"; color: row.tint; from: 20; to: 80 }
    Gauge { label: "GPU memory"; sensor: "gpu/gpu0/usedPercent"; color: row.tint; from: -5; to: 100 }
    Gauge { label: "GPU power"; sensor: "gpu/gpu0/power"; kind: "watt"; color: row.tint; to: 175 }
}
