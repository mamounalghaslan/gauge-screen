import QtQuick
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PlasmaComponents
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.plasma.plasmoid

PlasmoidItem {
    id: root

    readonly property GaugeApp gauges: GaugeApp {}
    readonly property var pageNames: [i18n("Gauges"), i18n("Syncyard"), i18n("Mascot")]

    readonly property string statusText: {
        if (!gauges.running) {
            return i18n("Not running. Choose a page to start it.")
        }
        if (!gauges.connected) {
            return i18n("The small screen is not connected.")
        }
        return i18n("Super+G goes to the next page.")
    }

    Plasmoid.icon: "speedometer"
    Plasmoid.status: PlasmaCore.Types.ActiveStatus

    toolTipMainText: i18n("Gauge Screen")
    toolTipSubText: gauges.connected ? (pageNames[gauges.page - 1] ?? "") : statusText

    fullRepresentation: PlasmaExtras.Representation {
        Layout.preferredWidth: Kirigami.Units.gridUnit * 26
        Layout.preferredHeight: Kirigami.Units.gridUnit * 11
        Layout.minimumWidth: Kirigami.Units.gridUnit * 21
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10

        header: PlasmaExtras.PlasmoidHeading {
            RowLayout {
                anchors.fill: parent

                Kirigami.Heading {
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.smallSpacing
                    level: 1
                    text: i18n("Gauge Screen")
                }
                PlasmaComponents.ToolButton {
                    visible: root.gauges.running
                    icon.name: "application-exit"
                    text: i18n("Turn off")
                    onClicked: root.gauges.quit()
                }
            }
        }

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.margins: Kirigami.Units.largeSpacing
                Layout.bottomMargin: 0
                spacing: Kirigami.Units.largeSpacing
                uniformCellSizes: true

                Repeater {
                    model: root.pageNames

                    PlasmaComponents.Button {
                        id: button
                        required property int index
                        required property string modelData

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        // Follows the app, not the click.
                        checked: root.gauges.page === index + 1
                        Accessible.name: modelData
                        onClicked: {
                            root.gauges.showPage(index + 1)
                            root.expanded = false
                        }

                        contentItem: ColumnLayout {
                            spacing: 0
                            Item { Layout.fillHeight: true }
                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: button.index + 1
                                font { pointSize: Kirigami.Theme.defaultFont.pointSize * 2; bold: true }
                            }
                            PlasmaComponents.Label {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: button.modelData
                                elide: Text.ElideRight
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }
                }
            }

            PlasmaComponents.Label {
                Layout.fillWidth: true
                Layout.margins: Kirigami.Units.largeSpacing
                Layout.topMargin: 0
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: root.statusText
            }
        }
    }
}
