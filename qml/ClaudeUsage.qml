import QtQuick

// The Claude weekly and Fable limits, from the file that the claude-usage-fetch
// timer (qml-claude-usage-bars) rewrites every 3 minutes.
Item {
    id: root

    property url file
    property var usage: null
    property real now: Date.now() / 1000

    readonly property bool stale: !usage || !usage.ok || now - (usage.fetched_at ?? 0) > 15 * 60
    // The fuller of the two limits; 0 while the numbers are too old to trust.
    readonly property real highestPercent: stale ? 0 : Math.max(usage.weekly?.percent ?? 0, usage.fable?.percent ?? 0)

    function reload() {
        const request = new XMLHttpRequest()
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE) {
                return
            }
            root.now = Date.now() / 1000
            try {
                root.usage = JSON.parse(request.responseText)
            } catch (e) {
                root.usage = null
            }
        }
        request.open("GET", root.file)
        request.send()
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.reload()
    }
}
