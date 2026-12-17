import QtQuick

import org.kde.ksysguard.sensors as Sensors

import "mascot.js" as Mascot

// Page 3: a face that lives on this machine and feels what it is going through.
// What it feels and does is decided in mascot.js; this file keeps it moving.
Item {
    id: page

    required property ClaudeUsage claude

    readonly property bool asleep: app.locked

    // Smoothed readings and the feelings they cause.
    property var readings: ({})
    property var signals: Mascot.signals({})

    property var pose: Mascot.restingPose(signals, false)
    property string actName: ""
    property string lastAct: ""
    property real actTime: 0
    property real untilNextAct: 3
    property bool wasHot: false

    // Small life signs, independent of what it is doing.
    property real clock: 0
    property real blinkTime: -2 // counts up; the eyes shut briefly around 0
    property real glanceX: 0
    property real glanceY: 0
    property real untilGlance: 2

    function between(low, high) {
        return low + Math.random() * (high - low)
    }

    function play(name) {
        if (Mascot.act(name) && !asleep) {
            actName = name
            actTime = 0
        }
    }

    function feel() {
        const raw = {
            cpu: cpu.value, gpu: gpu.value, memory: memory.value, download: download.value,
            temp: Math.max(Number(cpuTemp.value) || 0, Number(gpuTemp.value) || 0) || undefined,
            fan: Math.max(Mascot.ramp(cpuFan.value, 1700, 4500), Mascot.ramp(gpuFan.value, 1700, 4200),
                          Mascot.ramp(systemFan.value, 2900, 6000))
        }
        const next = {}
        for (const key in raw) {
            next[key] = Mascot.smooth(readings[key], raw[key], senses.interval / 1000, 5)
        }
        next.claude = claude.highestPercent
        readings = next
        signals = Mascot.signals(next)

        if (signals.hot > 0.5) {
            wasHot = true
        } else if (wasHot && signals.hot < 0.1) {
            wasHot = false
            play("phew")
        }
    }

    function advance(seconds) {
        const step = Math.min(seconds, 0.1) // the display may have slept in between
        clock += step

        // What it is doing, or when it will do something next.
        let target = Mascot.restingPose(signals, asleep)
        const playing = Mascot.act(actName)
        if (playing) {
            actTime += step
            if (actTime < playing.seconds) {
                target = Mascot.poseAt(playing, actTime, target)
            } else {
                lastAct = actName
                actName = ""
                untilNextAct = between(8, 20)
            }
        } else if (!asleep) {
            untilNextAct -= step
            if (untilNextAct <= 0) {
                play(Mascot.choose(signals, lastAct, Math.random))
            }
            untilGlance -= step
            if (untilGlance <= 0) {
                untilGlance = between(1.5, 5)
                const straight = Math.random() < 0.4
                glanceX = straight ? 0 : between(-45, 45)
                glanceY = straight ? 0 : between(-22, 22)
            }
            target.gazeX += glanceX
            target.gazeY += glanceY
        }
        pose = Mascot.ease(pose, target, seconds)

        blinkTime += step
        if (blinkTime > 0.16) {
            blinkTime = -between(1.8, 6)
        }
    }

    onAsleepChanged: {
        actName = ""
        untilNextAct = between(4, 8)
        if (!asleep) {
            play("wakeUp")
        }
    }

    Connections {
        target: app
        function onActRequested(name) { page.play(name) }
    }

    Sensors.Sensor { id: cpu; sensorId: "cpu/all/usage" }
    Sensors.Sensor { id: gpu; sensorId: "gpu/gpu0/usage" }
    Sensors.Sensor { id: cpuTemp; sensorId: "cpu/all/averageTemperature" }
    Sensors.Sensor { id: gpuTemp; sensorId: "gpu/gpu0/temperature" }
    Sensors.Sensor { id: memory; sensorId: "memory/physical/usedPercent" }
    Sensors.Sensor { id: download; sensorId: "network/wlp130s0f0/downloadBits" }
    Sensors.Sensor { id: cpuFan; sensorId: "lmsensors/lenovo_wmi_other-virtual-0/fan1" }
    Sensors.Sensor { id: gpuFan; sensorId: "lmsensors/lenovo_wmi_other-virtual-0/fan2" }
    Sensors.Sensor { id: systemFan; sensorId: "lmsensors/lenovo_wmi_other-virtual-0/fan4" }

    Timer {
        id: senses
        interval: 500
        running: true
        repeat: true
        onTriggered: page.feel()
    }

    FrameAnimation {
        running: page.visible
        onTriggered: page.advance(frameTime)
    }

    MascotFace {
        readonly property real breath: Math.sin(page.clock * (page.asleep ? 1.3 : 2.1))
        readonly property real shake: page.pose.tremble

        width: parent.width
        height: parent.height
        x: Math.sin(page.clock * 71) * shake
        y: breath * (page.asleep ? 9 : 4) + Math.sin(page.clock * 83) * shake
        scale: 1 + breath * 0.012

        pose: page.pose
        phase: page.clock * 9
        blink: page.pose.blink < 0.5 ? 0 : Math.max(0, 1 - Math.abs(page.blinkTime - 0.08) / 0.08)
        tint: Mascot.heatColor(page.readings.temp)
        Behavior on tint { ColorAnimation { duration: 500 } }
    }
}
