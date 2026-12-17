// Follows one llama.cpp server through its /slots replies. No QML in here, so
// tests/llm.test.js can run it.
//
// Things /slots does that matter here (build 13112):
// - While busy, input = cached + processed. How long the prompt will be in total
//   is not reported until it has all been read.
// - When an answer ends the counts go back to 0, but n_prompt_tokens keeps the
//   number of tokens in the context. The last written token is not in it.

const NOTHING = {
    status: "off",      // off, loading, hidden (no status page), idle, reading, writing
    context: null, contextMax: null,
    input: null, cached: null, output: null, outputMax: null,
    readSpeed: null, readBest: null, writeSpeed: null, writeBest: null,
    // For following one answer from poll to poll
    slot: null, task: null, began: null, readFrom: 0, samples: []
}
// The writing speed is averaged over this many seconds.
const WINDOW = 3
// A read shorter than this cannot be timed from a few polls a second.
const SHORTEST_READ = 0.45

function start() {
    return Object.assign({}, NOTHING)
}

function pick(slots, last) {
    return slots.find(s => s.is_processing) ?? slots.find(s => s.id === last) ?? slots[0]
}

function rate(samples) {
    const a = samples[0], b = samples[samples.length - 1]
    return samples.length > 1 && b[0] > a[0] ? (b[1] - a[1]) / (b[0] - a[0]) : null
}

// state: what start() or the last step() returned. reply: { code, slots }, with
// code 0 when there was no connection. now: seconds on any steady clock.
function step(state, reply, now) {
    if (reply.code === 0) return start()
    if (reply.code === 503) return Object.assign(start(), { status: "loading" })
    if (reply.code !== 200 || !Array.isArray(reply.slots) || reply.slots.length === 0) {
        return Object.assign(start(), { status: "hidden" })
    }

    const s = pick(reply.slots, state.slot)
    const next = Object.assign({}, state, { slot: s.id, contextMax: s.n_ctx ?? null, context: s.n_prompt_tokens ?? 0 })
    const task = s.id_task ?? null
    const sameAnswer = task !== null && task === state.task && s.id === state.slot
    if (!sameAnswer) {
        Object.assign(next, { task: task, began: now, samples: [], input: null, cached: null, output: null,
                              outputMax: null, readSpeed: null, writeSpeed: null })
    }

    if (!s.is_processing) {
        next.status = "idle"
        if (sameAnswer && state.status === "writing") {
            next.output = Math.max(state.output, next.context - state.input + 1)
        }
        return next
    }

    const processed = s.n_prompt_tokens_processed ?? 0
    next.cached = s.n_prompt_tokens_cache ?? 0
    next.input = next.cached + processed
    next.output = s.next_token?.[0]?.n_decoded ?? 0
    if (!sameAnswer) next.readFrom = processed

    const room = Math.max(0, next.contextMax - next.input)
    const limit = s.params?.n_predict ?? -1
    next.outputMax = limit > 0 ? Math.min(limit, room) : room

    const reading = next.output === 0
    next.status = reading ? "reading" : "writing"
    const took = now - next.began
    if (reading || state.status === "reading" && sameAnswer) {
        if (took >= SHORTEST_READ && processed > next.readFrom) {
            next.readSpeed = (processed - next.readFrom) / took
            if (!reading) next.readBest = Math.max(state.readBest ?? 0, next.readSpeed)
        }
    }
    if (!reading) {
        next.samples = next.samples.concat([[now, next.output]]).filter(([at]) => now - at <= WINDOW)
        next.writeSpeed = rate(next.samples) ?? next.writeSpeed
        if (next.writeSpeed !== null) next.writeBest = Math.max(state.writeBest ?? 0, next.writeSpeed)
    }
    return next
}

// The name given with --alias, or else the file name without the clutter.
function modelName(props) {
    const name = props.model_alias || props.model_path || ""
    return name.split("/").pop().replace(/\.gguf$/i, "").replace(/-\d{5}-of-\d{5}$/, "")
}

if (typeof module !== "undefined") {
    module.exports = { start, step, modelName }
}
