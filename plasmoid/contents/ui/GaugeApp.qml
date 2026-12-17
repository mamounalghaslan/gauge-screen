import QtQuick

import org.kde.plasma.plasma5support as P5Support
import org.kde.plasma.workspace.dbus as DBus

// Everything the widget knows about, and asks of, the gauge-screen app.
Item {
    id: root

    readonly property string service: "local.gaugescreen"
    readonly property string path: "/GaugeScreen"
    readonly property string iface: "local.gaugescreen1"

    // Advances on every change, so the bindings below read the map again.
    property int revision: 0

    readonly property bool running: watcher.registered
    readonly property bool connected: { revision; return running && props.properties?.Connected === true }
    readonly property int page: { revision; return running ? Number(props.properties?.Page ?? 0) : 0 }

    // Shows a page, starting the app first if needed.
    function showPage(number) {
        if (running) {
            call("ShowPage", [new DBus.int32(number)])
        } else {
            // Its own unit, so restarting Plasma does not take the app down.
            launcher.connectSource("systemd-run --user --collect --quiet -- \"$HOME/.local/bin/gauge-screen\" --page " + number)
        }
    }

    function quit() { call("Quit", []) }

    function call(member, args) {
        DBus.SessionBus.asyncCall({
            service: root.service, path: root.path, iface: root.iface, member: member, arguments: args
        }, () => {}, error => console.warn("gauge-screen:", member, "failed:", error?.error?.message ?? error))
    }

    P5Support.DataSource {
        id: launcher
        engine: "executable"
        onNewData: (source, data) => {
            if (data["exit code"] !== 0) {
                console.warn("gauge-screen: could not start:", data["stderr"])
            }
            disconnectSource(source)
        }
    }

    DBus.DBusServiceWatcher {
        id: watcher
        busType: DBus.BusType.Session
        watchedService: root.service
        onRegisteredChanged: {
            if (registered) {
                props.updateAll()
            }
            root.revision++
        }
    }

    DBus.Properties {
        id: props
        busType: DBus.BusType.Session
        service: root.service
        path: root.path
        iface: root.iface
        onPropertiesChanged: root.revision++
        onRefreshed: root.revision++
    }
}
