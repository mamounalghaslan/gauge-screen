import QtQuick

import "grid.js" as Grid

// Page 1: every gauge from the top panel.
Item {
    id: board

    required property ClaudeUsage claude

    readonly property color cpu: "#00ff00"
    readonly property color disk: "#3465ec"
    readonly property color wifi: "#e632dc"
    readonly property color wifiUp: "#ff8cfa"
    readonly property color fan: "#e63232"

    // Six dial columns, three dial rows and the bars below. The fans and Wi-Fi
    // cards stand upright at the edges, so each row has three cards.
    readonly property int gap: Grid.GAP
    readonly property real column: (width - gap * 4) / 6
    readonly property int rowHeight: Grid.ROW

    function columnX(cards, columns) { return gap * (cards + 1) + column * columns }
    function rowY(rows) { return gap * (rows + 1) + rowHeight * rows }

    component Gauge: Dial {
        width: board.column
        height: parent ? parent.height : 0
    }
    // A dial in a DialColumn, as tall as one in a DialGroup.
    component StackedGauge: Dial {
        width: board.column
        height: board.rowHeight - 12
    }

    DialColumn {
        x: board.columnX(0, 0); y: board.rowY(0)
        width: board.column; height: board.rowHeight * 3 + board.gap * 2
        gap: board.gap
        StackedGauge { label: "CPU fan"; sensor: "lmsensors/lenovo_wmi_other-virtual-0/fan1"; kind: "rpm"; color: board.fan; from: 1700; to: 4500 }
        StackedGauge { label: "GPU fan"; sensor: "lmsensors/lenovo_wmi_other-virtual-0/fan2"; kind: "rpm"; color: board.fan; from: 1700; to: 4200 }
        StackedGauge { label: "System fan"; sensor: "lmsensors/lenovo_wmi_other-virtual-0/fan4"; kind: "rpm"; color: board.fan; from: 2900; to: 6000 }
    }

    DialGroup {
        x: board.columnX(1, 1); y: board.rowY(0)
        width: board.column * 2; height: board.rowHeight
        CpuDials { column: board.column }
    }
    DialGroup {
        x: board.columnX(2, 3); y: board.rowY(0)
        width: board.column * 3; height: board.rowHeight
        Gauge { label: "SSD read"; sensor: "disk/nvme0n1/read"; kind: "bytesPerSecond"; color: board.disk; to: 2147483648 }
        Gauge { label: "SSD write"; sensor: "disk/nvme0n1/write"; kind: "bytesPerSecond"; color: board.disk; to: 2147483648 }
        Gauge { label: "SSD temp"; sensor: "lmsensors/nvme-pci-0100/temp1"; kind: "celsius"; color: board.disk; from: 20; to: 80 }
    }

    DialGroup {
        x: board.columnX(1, 1); y: board.rowY(1)
        width: board.column * 4; height: board.rowHeight
        GpuDials { column: board.column }
    }
    DialGroup {
        x: board.columnX(1, 1); y: board.rowY(2)
        width: board.column * 4; height: board.rowHeight
        MemoryDials { column: board.column }
    }

    DialColumn {
        x: board.columnX(2, 5); y: board.rowY(1)
        width: board.column; height: board.rowHeight * 2 + board.gap
        gap: board.gap
        StackedGauge { label: "Wi-Fi temp"; sensor: "lmsensors/iwlwifi_1-virtual-0/temp1"; kind: "celsius"; color: board.wifi; from: 20; to: 80 }
        StackedGauge {
            label: "Wi-Fi"; kind: "bitsPerSecond"; to: 500000000
            sensor: "network/wlp130s0f0/downloadBits"; color: board.wifi
            secondSensor: "network/wlp130s0f0/uploadBits"; secondColor: board.wifiUp
        }
    }

    // The bars meet below the GPU card, between the memory and power dials.
    Card {
        x: board.columnX(0, 0); y: board.rowY(3)
        width: board.column * 4 + board.gap; height: board.rowHeight
        CoreBars { anchors { fill: parent; margins: 9 } count: coreCount; color: board.cpu }
    }
    Card {
        x: board.columnX(2, 4); y: board.rowY(3)
        width: board.column * 2; height: board.rowHeight
        ClaudeBars { anchors { fill: parent; margins: 9 } source: board.claude }
    }
}
