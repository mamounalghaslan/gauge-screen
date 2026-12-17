import QtQuick

// Asks a server on this machine for its status pages, a few times a second.
Item {
    id: root

    property int port
    property var paths: []
    property bool running: true
    property bool busy: false // ask more often

    // Every page was asked for, in order. code: 200, or that of the first one that
    // failed, with 0 for no connection. replies: what each page said, as far as it got.
    signal answered(int code, var replies)

    property var pending: null
    property real asked: 0

    // An optional port asks somewhere other than this poller's port.
    function get(path, done, other) {
        const request = new XMLHttpRequest()
        request.onreadystatechange = () => {
            if (request.readyState === XMLHttpRequest.DONE) {
                let reply = null
                try {
                    reply = JSON.parse(request.responseText)
                } catch (e) {
                    // Not JSON: the caller goes by the status code.
                }
                done(request.status, reply)
            }
        }
        request.open("GET", "http://127.0.0.1:" + (other ?? port) + path)
        request.send()
        return request
    }

    function ask(replies) {
        const request = get(paths[replies.length], (code, reply) => {
            if (pending !== request) {
                return
            }
            pending = null
            const all = replies.concat([reply])
            if (code === 200 && all.length < paths.length) {
                ask(all)
            } else {
                answered(code, all)
            }
        })
        pending = request
    }

    function poll() {
        const now = Date.now() / 1000
        if (pending) {
            // A server deep in work answers late; only give up after a while.
            if (now - asked < 10) {
                return
            }
            const stuck = pending
            pending = null
            stuck.abort()
        }
        asked = now
        ask([])
    }

    Timer {
        interval: root.busy ? 250 : 500
        running: root.running
        repeat: true
        triggeredOnStart: true
        onTriggered: root.poll()
    }
}
