// The mascot's brain: what it feels, what it does about it, and what each
// expression looks like. No QML in here, so tests/mascot.test.js can run it.
//
// A pose is a flat set of numbers (pixels on the 960x640 board, degrees for
// tilt and roll). Adding an act means adding one entry to ACTS.

// Eyes and mouth are the same kind of shape: a line between two corners, with an
// upper and a lower edge that bulge by "top" and "bottom".
//   eye:   top counts upwards, bottom downwards. 50/50 is round, 0/0 a line,
//          40/-28 a happy arch, -18/26 a sleeping one.
//   mouth: both count downwards. Equal values are a curved line (40/40 a smile,
//          -25/-25 a frown); bottom larger than top opens it.
const REST = {
    leftTop: 54, leftBottom: 54, leftTilt: 0,
    rightTop: 54, rightBottom: 54, rightTilt: 0, // tilt > 0: inner end down (cross)
    eyeWidth: 34,
    gazeX: 0, gazeY: 0,                          // eyes and mouth move, eyes further
    mouthWidth: 92, mouthTop: 44, mouthBottom: 44, mouthX: 0,
    wobble: 0,                                   // wavy mouth
    bodyX: 0, bodyY: 0, roll: 0, size: 1,
    tremble: 0,
    blink: 1                                     // 0 keeps it from blinking
}

function eyes(top, bottom, tilt) {
    return { leftTop: top, leftBottom: bottom, leftTilt: tilt ?? 0,
             rightTop: top, rightBottom: bottom, rightTilt: tilt ?? 0 }
}
function mouth(width, top, bottom) {
    return { mouthWidth: width, mouthTop: top, mouthBottom: bottom }
}
// Combines partial poses; later ones win. (QML's JavaScript has no { ...a }.)
function look() {
    return Object.assign.apply(null, [{}].concat(Array.prototype.slice.call(arguments)))
}
const CLOSED = eyes(0, 0)
const HAPPY = eyes(44, -30)
const SQUEEZED = eyes(12, 4, 24)
const DROOPY = eyes(4, 34, -10)

// Repeats a group of [time, pose] frames.
function repeat(times, every, frames) {
    const out = []
    for (let i = 0; i < times; ++i) {
        for (const [at, pose] of frames) {
            out.push([i * every + at, pose])
        }
    }
    return out
}

// when: the signal that calls for it, "idle", or "" for acts that are only
// triggered by an event. frames: [seconds from the start, what differs from rest].
const ACTS = {
    // Idle
    lookAround: { when: "idle", seconds: 4.4, frames: [
        [0, { gazeX: -110, gazeY: -10 }], [1.3, { gazeX: 110, gazeY: -20 }],
        [2.6, { gazeX: 40, gazeY: 60 }], [3.6, {}]] },
    wink: { when: "idle", seconds: 1.5, frames: [
        [0, { rightTop: 10, rightBottom: -4, roll: 5, mouthX: 14, mouthTop: 50, mouthBottom: 62, blink: 0 }],
        [0.9, { blink: 0 }]] },
    think: { when: "idle", seconds: 5, frames: [
        [0, look({ gazeX: 70, gazeY: -44, leftTop: 30, leftBottom: 40, roll: -4 }, mouth(34, -6, -6), { mouthX: 26 })],
        [2, look({ gazeX: -60, gazeY: -46, rightTop: 30, rightBottom: 40, roll: 4 }, mouth(34, -6, -6), { mouthX: -26 })],
        [4, look(eyes(64, 60), { gazeY: -16 }, mouth(70, 20, 66))]] },
    shakeHead: { when: "idle", seconds: 2.4, frames: [
        [0, look(CLOSED, { bodyX: -70 }, mouth(60, 4, 4))], [0.4, look(CLOSED, { bodyX: 70 }, mouth(60, 4, 4))],
        [0.8, look(CLOSED, { bodyX: -60 }, mouth(60, 4, 4))], [1.2, look(CLOSED, { bodyX: 50 }, mouth(60, 4, 4))],
        [1.6, {}]] },
    yawn: { when: "idle", seconds: 3.6, frames: [
        [0, look(eyes(24, 30), mouth(40, -10, 24))],
        [0.7, look(CLOSED, mouth(58, -50, 92), { bodyY: -18, blink: 0 })],
        [2.4, look(eyes(14, 34), mouth(60, 14, 14))]] },
    whistle: { when: "idle", seconds: 4, frames: repeat(4, 0.9, [
        [0, look(HAPPY, mouth(17, -15, 17), { mouthX: 18, roll: 7 })],
        [0.45, look(HAPPY, mouth(22, -20, 22), { mouthX: 18, roll: -7 })]]) },
    grin: { when: "idle", seconds: 2.4, frames: [
        [0, look(HAPPY, mouth(112, 10, 84), { bodyY: -16, size: 1.06 })], [1.7, {}]] },

    // Working
    strain: { when: "cpu", seconds: 4, frames: [
        [0, look(SQUEEZED, mouth(78, -10, 22), { wobble: 5, tremble: 5, size: 1.05 })],
        [2.8, look(CLOSED, mouth(36, -14, 22), { bodyY: 14 })]] },
    grumble: { when: "cpu", seconds: 3, frames: [
        [0, look(eyes(26, 46, 16), mouth(64, -22, -22), { roll: -4 })],
        [1.1, look(eyes(26, 46, 16), mouth(64, -22, -22), { roll: 4, gazeX: 50 })],
        [2.2, look(eyes(30, 44, 10), mouth(56, -10, -10))]] },
    exercise: { when: "gpu", seconds: 5.2, frames: repeat(5, 1, [
        [0, look(eyes(20, 16, 14), mouth(60, -4, 14), { bodyY: 74, size: 0.96, tremble: 2 })],
        [0.5, look(eyes(50, 50), mouth(26, -20, 26), { bodyY: -74, size: 1.04 })]]) },

    // Hot
    fever: { when: "hot", seconds: 5, frames: [
        [0, look(DROOPY, mouth(70, -8, -8), { wobble: 9, roll: -8, bodyX: -24, bodyY: 14 })],
        [1.6, look(DROOPY, mouth(70, -8, -8), { wobble: 9, roll: 8, bodyX: 24, bodyY: 14 })],
        [3.2, look(DROOPY, mouth(70, -8, -8), { wobble: 9, roll: -6, bodyX: -16, bodyY: 18 })]] },
    pant: { when: "hot", seconds: 4, frames: repeat(8, 0.46, [
        [0, look(eyes(10, 36, -8), mouth(52, 0, 74), { bodyY: 8 })],
        [0.23, look(eyes(10, 36, -8), mouth(52, 0, 36), { bodyY: -4 })]]) },
    phew: { when: "", seconds: 3.2, frames: [
        [0, look(eyes(60, 56), mouth(30, -16, 16), { bodyY: -14 })],
        [0.8, look(CLOSED, mouth(24, -14, 20), { bodyY: 20, size: 0.97 })],
        [2, look(HAPPY)]] },

    // Other gauges
    windy: { when: "fan", seconds: 4.2, frames: repeat(3, 1.4, [
        [0, look(eyes(8, 10, 6), mouth(66, 6, 6), { wobble: 7, bodyX: 52, roll: 7, tremble: 2 })],
        [0.7, look(eyes(12, 12, 6), mouth(60, 6, 6), { wobble: 7, bodyX: 30, roll: 4, tremble: 2 })]]) },
    stuffed: { when: "memory", seconds: 3.6, frames: [
        [0, look(eyes(64, 64), { eyeWidth: 40 }, mouth(128, -20, 34), { size: 1.08 })],
        [1.4, look(eyes(64, 64), { eyeWidth: 40 }, mouth(136, -26, 40), { size: 1.12, gazeX: 40 })],
        [2.6, look(CLOSED, mouth(60, -6, 14), { bodyY: 16 })]] },
    chomp: { when: "download", seconds: 3.4, frames: repeat(6, 0.5, [
        [0, look(eyes(56, 50), { gazeY: -20 }, mouth(84, -30, 84))],
        [0.25, look(HAPPY, mouth(84, 24, 24), { bodyY: 10 })]]) },
    nervous: { when: "claude", seconds: 3.8, frames: repeat(3, 1.2, [
        [0, look(eyes(48, 44, -12), { gazeX: -95, gazeY: 24 }, mouth(46, -8, -8), { wobble: 6, tremble: 2 })],
        [0.6, look(eyes(48, 44, -12), { gazeX: 95, gazeY: 24 }, mouth(46, -8, -8), { wobble: 6, tremble: 2 })]]) },

    // Waking up when the screen is unlocked
    wakeUp: { when: "", seconds: 2.6, frames: [
        [0, look(eyes(76, 76), { eyeWidth: 40 }, mouth(30, -30, 34), { bodyY: -46, size: 1.08, blink: 0 })],
        [1, { gazeX: -60 }], [1.6, look(HAPPY, mouth(104, 12, 90))]] }
}
const actNames = Object.keys(ACTS)

function known(value) {
    return value !== undefined && value !== null && value !== "" && isFinite(Number(value))
}

// 0 below "from", 1 above "to". A missing reading counts as 0.
function ramp(value, from, to) {
    return known(value) ? Math.max(0, Math.min(1, (Number(value) - from) / (to - from))) : 0
}

// Follows a reading with a lag of about "tau" seconds.
function smooth(previous, raw, seconds, tau) {
    if (!known(raw)) return previous
    if (!known(previous)) return Number(raw)
    return previous + (Number(raw) - previous) * (1 - Math.exp(-seconds / tau))
}

// Readings to feelings, each 0 (not at all) to 1 (fully). cpu, gpu, memory and
// claude are percentages, temp is in degrees, fan is 0-1 of the fans' range and
// download is in bits per second.
function signals(r) {
    return {
        cpu: ramp(r.cpu, 45, 85),
        gpu: ramp(r.gpu, 45, 85),
        hot: ramp(r.temp, 74, 90),
        fan: ramp(r.fan, 0.45, 0.9),
        memory: ramp(r.memory, 70, 92),
        download: ramp(r.download, 2e7, 2e8),
        claude: ramp(r.claude, 80, 98)
    }
}

const HEAT = [[60, [255, 255, 255]], [70, [255, 224, 74]], [80, [255, 154, 31]], [90, [255, 59, 48]]]

function heatColor(celsius) {
    const t = known(celsius) ? Number(celsius) : 0
    let i = 0
    while (i < HEAT.length - 2 && t > HEAT[i + 1][0]) ++i
    const part = ramp(t, HEAT[i][0], HEAT[i + 1][0])
    return "#" + HEAT[i][1].map((from, c) =>
        Math.round(from + (HEAT[i + 1][1][c] - from) * part).toString(16).padStart(2, "0")).join("")
}

function mix(a, b, part) {
    const out = {}
    for (const key in a) out[key] = a[key] + ((b[key] ?? a[key]) - a[key]) * part
    return out
}

// The face between acts. It already shows how things are going.
function restingPose(s, asleep) {
    if (asleep) {
        return look(REST, eyes(-16, 24), mouth(26, 4, 16), { bodyY: 34, roll: 5, blink: 0 })
    }
    const effort = Math.max(s.cpu, s.gpu)
    let pose = mix(REST, look(REST, eyes(38, 46, 8), mouth(72, 6, 6)), effort)
    pose = mix(pose, look(pose, eyes(16, 42, -8), mouth(64, -6, -6), { wobble: 4 }), s.hot)
    return pose
}

// Picks what to do next from what is true right now.
function choose(s, last, random) {
    const strongest = Math.max(...Object.values(s))
    const weights = []
    for (const name of actNames) {
        const when = ACTS[name].when
        if (name === last || when === "") continue
        const share = actNames.filter(other => ACTS[other].when === when).length
        const strength = when === "idle" ? Math.max(0.12, 1 - strongest) : s[when]
        if (strength > 0.1) weights.push([name, strength / share])
    }
    let roll = random() * weights.reduce((sum, [, weight]) => sum + weight, 0)
    for (const [name, weight] of weights) {
        roll -= weight
        if (roll < 0) return name
    }
    return weights[weights.length - 1][0]
}

function act(name) {
    return Object.prototype.hasOwnProperty.call(ACTS, name) ? ACTS[name] : null
}

function poseAt(playing, t, resting) {
    let pose = playing.frames[0][1]
    for (const [at, next] of playing.frames) {
        if (at <= t) pose = next
    }
    return look(resting, pose)
}

// Moves every number part of the way to its target; after a long gap, all the way.
function ease(current, target, seconds) {
    return mix(current, target, 1 - Math.exp(-seconds * 11))
}

if (typeof module !== "undefined") {
    module.exports = { actNames, ramp, smooth, signals, heatColor, restingPose, choose, act, poseAt, ease }
}
