import QtQuick

// A card with its dials stacked, each one lined up with a row of DialGroups.
Card {
    default property alias dials: column.data
    property real gap

    Column {
        id: column
        // Same margins as a DialGroup, and the gap between two DialGroups.
        anchors { fill: parent; topMargin: 8; bottomMargin: 4 }
        spacing: parent.gap + 12
    }
}
