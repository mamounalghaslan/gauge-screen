import QtQuick

import "llm.js" as Llm
import "basalt.js" as Basalt

// How a local LLM server managed by Syncyard is doing. Syncyard runs one model
// at a time, on the port of its runtime: 9931 for llama.cpp, 9932 for Basalt.
// Both are looked at for a server; whichever answers is followed, and how it
// answers decides the state machine: Basalt when its /metrics says so, the
// llama.cpp state machine otherwise. The probe runs at startup, and again when
// the server goes quiet or stops being the one it was, so a server swapped
// between runtimes is picked up while it can be.
Item {
    id: root

    // The ports to look for a server on, in order.
    property list<int> candidates: [9931, 9932]
    // Whether someone looks. Basalt is left alone otherwise, since it remembers
    // finished requests itself. llama.cpp does not: its speeds are timed from poll
    // to poll, and a swapped model shows only as a moment without an answer.
    property bool watching: true

    // Which state machine is in use, and its state.
    property bool basalt: false
    property var reading: Llm.start()

    // The name from /props in llama.cpp mode; Basalt names itself in /metrics.
    property string propsName: ""
    readonly property string model: basalt ? (reading.model ?? "") : propsName
    readonly property bool up: basalt ? model !== "" : ["idle", "reading", "writing"].includes(reading.status)

    onUpChanged: {
        if (!basalt) {
            propsName = ""
            if (up) {
                fetchName()
            }
        }
    }

    function fetchName() {
        poller.get("/props", (code, reply) => {
            propsName = code === 200 && reply ? Llm.modelName(reply) : ""
            // Up but no /props: the server is not llama.cpp. Asked once each time
            // a server comes up, so this one need not wait its turn.
            if (code !== 200) root.probe(true)
        })
    }

    // Asked often enough to notice a swapped server, rarely enough that an
    // offline one is not hammered while the page shows.
    property real probed: 0

    function probe(now = false) {
        const at = Date.now() / 1000
        if (!now && at - probed < 3) {
            return
        }
        probed = at
        probeAt(0, 0)
    }

    // Looks for a server on each candidate port, in order. The first one that is
    // ready is followed, or else the first one still loading (its port, 0 for
    // none). If there is neither, the port already followed stays, so its failing
    // polls keep the re-probe going.
    function probeAt(index, loading) {
        if (index >= candidates.length) {
            if (loading > 0) {
                // Which kind it is shows once it is up: see fetchName().
                follow(loading, false)
            } else if (poller.port <= 0) {
                poller.port = candidates[0]
            }
            return
        }
        const port = candidates[index]
        poller.get("/metrics", (code, reply) => {
            // Nothing answering on this port: try the next one.
            if (code === 0) {
                probeAt(index + 1, loading)
                return
            }
            // Only a server that answers Basalt's /metrics is Basalt; anything
            // else there may be llama.cpp.
            if (code === 200 && reply && reply.live) {
                follow(port, true)
                return
            }
            poller.get("/slots", (scode, sreply) => {
                if (scode === 200 && sreply) {
                    follow(port, false)
                } else {
                    probeAt(index + 1, loading || (scode === 503 ? port : 0))
                }
            }, port)
        }, port)
    }

    function follow(port, isBasalt) {
        const changed = port !== poller.port || isBasalt !== basalt
        poller.port = port
        if (changed) {
            reading = isBasalt ? Basalt.start() : Llm.start()
            basalt = isBasalt
        }
        poller.paths = isBasalt ? ["/metrics", "/slots"] : ["/slots"]
    }

    Component.onCompleted: probe()

    StatusPoller {
        id: poller
        running: root.watching || !root.basalt
        paths: ["/slots"]
        busy: root.reading.status === "reading" || root.reading.status === "writing"
        onAnswered: (code, replies) => {
            if (root.basalt) {
                root.reading = Basalt.step(root.reading, { code: code, metrics: replies[0], slots: replies[1] })
                // The server on the port is no longer Basalt: /metrics is gone,
                // not supported (llama.cpp says 501), or not its JSON. A server
                // that only refuses us (401, 403) stays Basalt, hidden, as today.
                if (code === 404 || code === 501 || (code === 200 && !replies[0])) root.probe()
            } else {
                root.reading = Llm.step(root.reading, { code: code, slots: replies[0] }, Date.now() / 1000)
            }
            // Nothing answering: something may have taken the port since.
            if (root.reading.status === "off") root.probe()
        }
    }
}