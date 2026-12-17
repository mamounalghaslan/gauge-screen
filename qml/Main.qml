import QtQuick
import QtQuick.Window

import org.kde.kirigami as Kirigami

// Shown, placed and hidden by the launcher (src/main.cpp), which also provides
// "app" with the current page.
Window {
    id: window

    width: 960
    height: 640
    title: "Gauge Screen"
    color: Kirigami.Theme.backgroundColor

    ClaudeUsage { id: claudeUsage; file: usageFile }
    // Syncyard runs its runtimes on fixed ports; look for a server on both.
    SyncyardServer { id: syncyardServer; candidates: syncyardPort > 0 ? [syncyardPort] : [9931, 9932]; watching: app.page === 2 && window.visible }

    // Drawn for 960x640 and scaled to whatever size the screen really is.
    Item {
        width: 960
        height: 640
        anchors.centerIn: parent
        scale: Math.min(window.width / width, window.height / height)

        GaugesPage { anchors.fill: parent; visible: app.page === 1; claude: claudeUsage }
        LlmPage { anchors.fill: parent; visible: app.page === 2; server: syncyardServer; serverName: "Syncyard" }
        MascotPage { anchors.fill: parent; visible: app.page === 3; claude: claudeUsage }
    }
}
