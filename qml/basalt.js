// Follows a Basalt server through its /metrics and /slots replies. No QML in
// here, so tests/basalt.test.js can run it.
//
// Things Basalt does that matter here (0.7.3):
// - Some numbers are still the previous request's when a new one begins: the read
//   speed until prefill_done is known, and prompt_ms, which is not used at all.
// - Finished requests stay on record, under the time they started. A record's
//   draft counts cover only the last part of an answer; the slot has them all.

const NOTHING = {
    status: "off",      // off, loading, hidden (not readable), unloaded, asleep, idle, reading, writing
    model: "", phase: "", percent: null, waiting: 0,
    context: null, contextMax: null,
    input: null, unread: 0, cached: null, output: null, outputMax: null,
    readSpeed: null, readBest: null, writeSpeed: null, writeBest: null,
    accepted: null, offered: null,
    // For following one request from poll to poll
    began: null, slot: null
}

function start() {
    return Object.assign({}, NOTHING)
}

function phaseName(phase) {
    if (phase === "thinking") return "Thinking"
    if (phase === "answering") return "Answering"
    return /tool call/.test(phase ?? "") ? "Tool call" : "Writing"
}

function roomFor(limit, contextMax, input) {
    const room = Math.max(0, contextMax - input)
    return limit > 0 ? Math.min(limit, room) : room
}

// The server's records count only long requests, so the one on show can be faster.
function fastest(record, current) {
    return record || current ? Math.max(record ?? 0, current ?? 0) : null
}

function follow(state, s, live) {
    const sameRequest = s.started === state.began
    const reading = s.state === "prefill"
    const input = s.prompt_tokens ?? 0
    const done = reading ? s.prefill_done ?? null : input
    const next = {
        status: reading ? "reading" : "writing",
        phase: reading ? "" : phaseName(live.phase),
        percent: reading && done !== null && input > 0 ? Math.floor(100 * done / input) : null,
        input: input, unread: input - (done ?? 0), cached: s.reused ?? null,
        output: s.generated ?? 0, outputMax: roomFor(s.max_tokens, s.n_ctx, input),
        readSpeed: sameRequest ? state.readSpeed : null,
        // Right after the first token the server has too little to go by.
        writeSpeed: sameRequest && state.status === "writing" ? s.tok_s || null : null,
        accepted: s.drafts_accepted ?? null, offered: s.drafts_offered ?? null,
        began: s.started, slot: s.id
    }
    if (reading && done !== null) next.readSpeed = live.prefill_tok_s_mean || null
    return next
}

function finished(state, record, slots) {
    const sameRequest = record.time === state.began
    const slot = slots.find(s => s.id === record.slot)
    const newlyRead = (record.prompt_tokens ?? 0) - (record.reused ?? 0)
    return {
        input: record.prompt_tokens ?? null, cached: record.reused ?? null, output: record.output_tokens ?? null,
        outputMax: sameRequest ? state.outputMax : null, // not on record
        readSpeed: newlyRead > 0 && record.prompt_ms > 0 ? newlyRead / (record.prompt_ms / 1000) : null,
        writeSpeed: record.decode_tok_s || null,
        accepted: slot?.drafts_accepted ?? null, offered: slot?.drafts_offered ?? null,
        began: record.time, slot: record.slot
    }
}

// state: what start() or the last step() returned. reply: { code, metrics, slots },
// with code 0 when there was no connection.
function step(state, reply) {
    if (reply.code === 0) return start()
    if (reply.code === 503) return Object.assign(start(), { status: "loading" })
    const m = reply.metrics
    const live = m?.live
    if (reply.code !== 200 || !live || !Array.isArray(reply.slots)) return Object.assign(start(), { status: "hidden" })

    const about = { model: m.engine?.model ?? "", waiting: live.queued ?? 0 }
    if (live.state === "loading" || live.state === "starting" || m.swap) {
        const percent = live.load?.percent
        return Object.assign(start(), about, { status: "loading", percent: percent >= 0 ? Math.floor(percent) : null })
    }
    if (live.state === "unloaded" || reply.slots.length === 0) return Object.assign(start(), about, { status: "unloaded" })

    const next = Object.assign({}, state, about)
    const running = reply.slots.filter(s => s.is_processing).sort((a, b) => b.started - a.started)[0]
    if (running) {
        Object.assign(next, follow(state, running, live))
    } else {
        Object.assign(next, { status: live.state === "asleep" ? "asleep" : "idle", phase: "", percent: null, unread: 0 })
        // Newest first. One that just ended can take a moment to appear; until then its numbers stay.
        const record = (m.requests ?? []).find(r => r.time >= (state.began ?? 0))
        if (record) Object.assign(next, finished(state, record, reply.slots))
    }

    const slot = reply.slots.find(s => s.id === next.slot) ?? reply.slots[0]
    next.context = slot.ctx_used ?? 0
    next.contextMax = slot.n_ctx ?? null
    next.readBest = fastest(m.best?.prefill?.tok_s, next.readSpeed)
    next.writeBest = fastest(m.best?.decode?.tok_s, next.writeSpeed)
    return next
}

if (typeof module !== "undefined") {
    module.exports = { start, step }
}
