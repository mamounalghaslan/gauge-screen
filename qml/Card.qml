import QtQuick
import org.kde.kirigami as Kirigami

// Bordered box that holds one group of gauges.
Rectangle {
    color: "transparent"
    radius: 6
    border.width: 1
    border.color: Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, 0.35)
}
