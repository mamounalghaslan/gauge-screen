import QtQuick

import org.kde.kirigami as Kirigami

import "format.js" as Format
import "grid.js" as Grid

// Page 2: how a local LLM server is doing, and the machine under it.
Item {
    id: board

    required property var server // SyncyardServer
    required property string serverName
    // The Drafts column appears only when the server reports draft counters.
    readonly property bool drafts: (now.offered ?? null) !== null

    readonly property var now: server.reading
    readonly property color cachedColor: "#6f5bc4"
    readonly property color inputColor: "#b9a6ff"
    readonly property color outputColor: "#2ee6c0"

    readonly property int gap: Grid.GAP
    readonly property real column: (width - gap * 3) / 6
    readonly property int rowHeight: Grid.ROW

    readonly property string statusText: {
        const percent = now.percent >= 0 ? " " + now.percent + "%" : ""
        const waiting = now.waiting > 0 ? " · " + now.waiting + " waiting" : ""
        switch (now.status) {
        case "off":      return "No " + serverName + " server running"
        case "hidden":   return "Server does not share its status"
        case "loading":  return "Loading model…" + percent + waiting
        case "unloaded": return "No model loaded" + waiting
        case "asleep":   return "Asleep" + waiting
        case "reading":  return "Reading" + percent + waiting
        case "writing":  return (now.phase || "Writing") + waiting
        default:         return "Idle" + waiting
        }
    }

    component Label: Text {
        color: Kirigami.Theme.textColor
        font { family: Kirigami.Theme.defaultFont.family; pixelSize: 18 }
    }

    // A coloured square and what it stands for in the context bar.
    component Key: Row {
        property color color
        property string text
        spacing: 7
        Rectangle { width: 14; height: 14; color: parent.color; anchors.verticalCenter: parent.verticalCenter }
        Label { text: parent.text }
    }

    // One "current / max" pair.
    component Figure: Item {
        id: number
        property string label
        property string kind: "tokens"
        property var current
        property var max

        width: parent ? parent.width / (board.drafts ? 7 : 6) : 0
        height: parent ? parent.height : 0

        Column {
            anchors.centerIn: parent
            spacing: 0

            Label { anchors.horizontalCenter: parent.horizontalCenter; text: number.label }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Format.format(number.kind, number.current).number
                font { pixelSize: board.drafts ? 34 : 38; bold: true }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "/ " + Format.format(number.kind, number.max).number
                font.pixelSize: 20
            }
        }
    }

    Column {
        x: board.gap
        y: board.gap
        spacing: board.gap

        Card {
            width: board.width - board.gap * 2
            height: board.rowHeight

            Label {
                id: status
                anchors { right: parent.right; top: parent.top; rightMargin: 14; topMargin: 10 }
                visible: board.server.up
                text: board.statusText
                color: board.now.status === "reading" ? board.inputColor
                     : board.now.status === "writing" ? board.outputColor : Kirigami.Theme.textColor
                font { pixelSize: 24; bold: true }
            }
            Label {
                anchors { left: parent.left; right: board.server.up ? status.left : parent.right; top: parent.top
                          leftMargin: 14; rightMargin: 14; topMargin: 10 }
                text: board.server.up ? board.server.model : board.statusText
                elide: Text.ElideMiddle
                font { pixelSize: 24; bold: true }
            }

            // The context window, filled in the order the model sees it.
            Rectangle {
                id: bar
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: 14; verticalCenterOffset: 2 }
                height: 30
                color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.14)
                clip: true

                component Part: Rectangle {
                    property var tokens
                    height: bar.height
                    width: board.now.contextMax > 0 ? bar.width * (tokens ?? 0) / board.now.contextMax : 0
                    Behavior on width { NumberAnimation { duration: 250 } }
                }

                Row {
                    Part { color: board.cachedColor; tokens: board.now.cached }
                    Part { color: board.inputColor; tokens: board.now.input === null ? 0 : board.now.input - board.now.cached - (board.now.unread ?? 0) }
                    // Not read yet, where the server says how much is to come.
                    Part { color: Qt.alpha(board.inputColor, 0.35); tokens: board.now.unread }
                    Part { color: board.outputColor; tokens: board.now.output }
                    // In use, but by an answer that was over before it could be followed.
                    Part { color: Kirigami.Theme.disabledTextColor; tokens: board.now.input === null ? board.now.context : 0 }
                }
            }

            Row {
                anchors { left: parent.left; bottom: parent.bottom; leftMargin: 14; bottomMargin: 10 }
                spacing: 24
                Key { color: board.cachedColor; text: "cached" }
                Key { color: board.inputColor; text: "new input" }
                Key { color: board.outputColor; text: "output" }
            }
            Label {
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: 14; bottomMargin: 10 }
                visible: board.now.contextMax > 0
                text: Format.format("tokens", board.now.contextMax - board.now.context).number + " free"
            }
        }

        Card {
            width: board.width - board.gap * 2
            height: board.rowHeight

            Row {
                anchors { fill: parent; leftMargin: board.gap / 2; rightMargin: board.gap / 2 }
                Figure { label: "Context"; current: board.now.context; max: board.now.contextMax }
                Figure { label: "Input"; current: board.now.input; max: board.now.contextMax }
                Figure { label: "Output"; current: board.now.output; max: board.now.outputMax }
                Figure { label: "Cached"; current: board.now.cached; max: board.now.input }
                Figure { label: "Read tok/s"; kind: "speed"; current: board.now.readSpeed; max: board.now.readBest }
                Figure { label: "Write tok/s"; kind: "speed"; current: board.now.writeSpeed; max: board.now.writeBest }
                // Tokens guessed ahead: how many were right, of how many.
                Figure { visible: board.drafts; label: "Drafts"; current: board.now.accepted; max: board.now.offered }
            }
        }

        Row {
            spacing: board.gap
            DialGroup {
                width: board.column * 4; height: board.rowHeight
                GpuDials { column: board.column }
            }
            DialGroup {
                width: board.column * 2; height: board.rowHeight
                CpuDials { column: board.column }
            }
        }

        Row {
            spacing: board.gap
            DialGroup {
                width: board.column * 4; height: board.rowHeight
                MemoryDials { column: board.column }
            }
            Card {
                width: board.column * 2; height: board.rowHeight
                CoreBars { anchors { fill: parent; margins: 9 } count: coreCount; color: "#00ff00" }
            }
        }
    }
}
