import QtQuick

import org.kde.kirigami as Kirigami

// Claude weekly and Fable limits as two bars.
Item {
    id: root

    required property ClaudeUsage source
    readonly property var rows: [
        { label: "Claude weekly", entry: source.usage?.weekly ?? null },
        { label: "Claude Fable", entry: source.usage?.fable ?? null }
    ]

    opacity: source.stale ? 0.5 : 1

    // Plasma uses a different highlight colour in unfocused windows, and this
    // window never has focus; always take the focused one.
    SystemPalette { id: active; colorGroup: SystemPalette.Active }

    Column {
        anchors.fill: parent
        id: lines
        spacing: 14

        Repeater {
            model: root.rows

            Item {
                id: line
                required property var modelData
                readonly property real percent: modelData.entry ? Math.max(0, Math.min(100, modelData.entry.percent)) : 0

                width: parent.width
                height: (lines.height - lines.spacing) / 2

                Text {
                    text: line.modelData.label
                    color: Kirigami.Theme.textColor
                    font { family: Kirigami.Theme.defaultFont.family; pixelSize: 18 }
                }
                Text {
                    anchors.right: parent.right
                    text: line.modelData.entry ? Math.round(line.modelData.entry.percent) + "%" : "–"
                    color: Kirigami.Theme.textColor
                    font { family: Kirigami.Theme.defaultFont.family; pixelSize: 18; bold: true }
                }
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: parent.height - 28 // below the text
                    color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.14)

                    Rectangle {
                        width: parent.width * line.percent / 100
                        height: parent.height
                        color: line.percent > 90 ? Kirigami.Theme.neutralTextColor : active.highlight
                    }
                    // Four gaps split the bar into 20% sections, as in the panel widget.
                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            x: parent.width * (index + 1) / 5 - 1
                            width: 2
                            height: parent.height
                            color: Kirigami.Theme.backgroundColor
                        }
                    }
                }
            }
        }
    }
}
