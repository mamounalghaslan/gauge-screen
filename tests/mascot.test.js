const test = require("node:test")
const assert = require("node:assert")
const m = require("../qml/mascot.js")

const calm = m.signals({})
const IDLE = ["lookAround", "wink", "think", "shakeHead", "yawn", "whistle", "grin"]
// A repeatable stand-in for Math.random.
function dice(seed) {
    return () => (seed = (seed * 16807) % 2147483647) / 2147483647
}
function tally(signals, rolls = 2000) {
    const random = dice(7), counts = {}
    for (let i = 0; i < rolls; ++i) {
        const name = m.choose(signals, "", random)
        counts[name] = (counts[name] ?? 0) + 1
    }
    return counts
}

test("colour follows heat and stays put outside the range", () => {
    assert.equal(m.heatColor(30), "#ffffff")
    assert.equal(m.heatColor(60), "#ffffff")
    assert.equal(m.heatColor(70), "#ffe04a")
    assert.equal(m.heatColor(80), "#ff9a1f")
    assert.equal(m.heatColor(90), "#ff3b30")
    assert.equal(m.heatColor(120), "#ff3b30")
    assert.equal(m.heatColor(undefined), "#ffffff")
    const halfway = m.heatColor(65)
    assert.notEqual(halfway, m.heatColor(60))
    assert.notEqual(halfway, m.heatColor(70))
})

test("ramp clamps, and a missing reading counts as nothing", () => {
    assert.equal(m.ramp(50, 50, 90), 0)
    assert.equal(m.ramp(70, 50, 90), 0.5)
    assert.equal(m.ramp(200, 50, 90), 1)
    for (const missing of [undefined, null, NaN, ""]) {
        assert.equal(m.ramp(missing, 50, 90), 0)
    }
})

test("with no readings at all, every signal is zero", () => {
    assert.deepEqual(new Set(Object.values(calm)), new Set([0]))
})

test("a one-second spike hardly registers, a steady load does", () => {
    let v = m.smooth(5, 100, 0.5, 5)
    v = m.smooth(v, 100, 0.5, 5)
    assert.ok(v < 30, "after 1 s: " + v)
    for (let i = 0; i < 60; ++i) v = m.smooth(v, 100, 0.5, 5)
    assert.ok(v > 99)
    assert.equal(m.smooth(undefined, 40, 0.5, 5), 40) // first reading
    assert.equal(m.smooth(40, undefined, 0.5, 5), 40) // sensor dropped out
})

test("a calm machine only gets idle acts, and all of them", () => {
    assert.deepEqual(Object.keys(tally(calm)).sort(), [...IDLE].sort())
})

test("a strong signal wins most of the time", () => {
    const counts = tally(m.signals({ gpu: 100 }))
    assert.ok(counts.exercise > 1200, JSON.stringify(counts))
})

test("when several things happen, each gets its turn", () => {
    const counts = tally(m.signals({ cpu: 100, gpu: 100, temp: 95, claude: 100 }))
    for (const name of ["strain", "exercise", "fever", "pant", "nervous"]) {
        assert.ok(counts[name] > 50, name + ": " + counts[name])
    }
})

test("the same act never plays twice in a row", () => {
    const random = dice(3)
    let last = ""
    for (let i = 0; i < 2000; ++i) {
        const next = m.choose(m.signals({ gpu: 100 }), last, random)
        assert.notEqual(next, last)
        last = next
    }
})

test("every act is well formed, and an unknown one is null", () => {
    const known = new Set(Object.keys(m.restingPose(calm, false)))
    for (const name of m.actNames) {
        const act = m.act(name)
        let before = -1
        for (const [at, pose] of act.frames) {
            assert.ok(at > before && at < act.seconds, name + " at " + at)
            before = at
            for (const key of Object.keys(pose)) assert.ok(known.has(key), name + ": " + key)
        }
        assert.equal(act.frames[0][0], 0, name)
    }
    assert.equal(m.act("no-such-act"), null)
    assert.equal(m.act("toString"), null)
})

test("parts an act does not mention keep their resting value", () => {
    const rest = m.restingPose(calm, false)
    const pose = m.poseAt(m.act("wink"), 0.1, rest)
    assert.equal(pose.mouthWidth, m.act("wink").frames[0][1].mouthWidth ?? rest.mouthWidth)
    assert.deepEqual(Object.keys(pose).sort(), Object.keys(rest).sort())
})

test("easing approaches the target and survives a long gap", () => {
    const from = m.restingPose(calm, false), to = m.restingPose(calm, true)
    const step = m.ease(from, to, 0.016)
    assert.ok(step.leftTop < from.leftTop && step.leftTop > to.leftTop)
    const later = m.ease(from, to, 60)
    for (const key of Object.keys(to)) assert.ok(Math.abs(later[key] - to[key]) < 1e-6, key)
})

test("the resting face shows strain, heat and sleep", () => {
    const calmFace = m.restingPose(calm, false)
    const hot = m.restingPose(m.signals({ temp: 95 }), false)
    assert.ok(hot.mouthTop < calmFace.mouthTop, "smiles less")
    assert.ok(hot.leftTop < calmFace.leftTop, "droopier")
    const asleep = m.restingPose(m.signals({ temp: 95, gpu: 100 }), true)
    assert.ok(asleep.leftTop <= 0, "eyes closed even under load")
})

test("sticks to JavaScript that QML understands", () => {
    const source = require("node:fs").readFileSync(require.resolve("../qml/mascot.js"), "utf8")
        .replace(/\/\/.*/g, "")
    assert.doesNotMatch(source, /[{,]\s*\.\.\.[^)\]]*\}/, "object spread")
})

test("no act runs off the 960x640 screen", () => {
    const zoom = 1.5, line = 9, edge = 8 // zoom and line width as in MascotFace.qml
    for (const name of m.actNames) {
        const act = m.act(name)
        for (const [at] of act.frames) {
            const p = m.poseAt(act, at, m.restingPose(calm, false))
            const corners = [
                [-150 + p.gazeX - p.eyeWidth, -70 + p.gazeY - p.leftTop], [-150 + p.gazeX - p.eyeWidth, -70 + p.gazeY + p.leftBottom],
                [150 + p.gazeX + p.eyeWidth, -70 + p.gazeY - p.rightTop], [150 + p.gazeX + p.eyeWidth, -70 + p.gazeY + p.rightBottom],
                [p.mouthX + p.gazeX * 0.4, 92 + p.gazeY * 0.4 + p.mouthBottom + p.wobble]]
            const a = p.roll * Math.PI / 180
            for (const [x, y] of corners) {
                const left = (x * Math.cos(a) - y * Math.sin(a)) * p.size * zoom + p.bodyX
                const down = (x * Math.sin(a) + y * Math.cos(a)) * p.size * zoom + p.bodyY
                assert.ok(Math.abs(left) + line * zoom + edge < 480, `${name} at ${at}: x ${left}`)
                assert.ok(Math.abs(down) + line * zoom + edge < 320, `${name} at ${at}: y ${down}`)
            }
        }
    }
})
