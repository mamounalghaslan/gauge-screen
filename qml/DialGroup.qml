import QtQuick

// A card with its dials side by side, each one grid column wide.
Card {
    default property alias dials: row.data

    Row {
        id: row
        anchors { fill: parent; topMargin: 8; bottomMargin: 4 }
    }
}
