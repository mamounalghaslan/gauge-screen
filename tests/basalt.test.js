const test = require("node:test")
const assert = require("node:assert")
const { start, step } = require("../qml/basalt.js")

// Replies as Basalt 0.7.3 gives them, cut down to what is used; numbers recorded from a real run.
const idleSlot = { id: 0, n_ctx: 262144, is_processing: false, state: "idle", tok_s: 0, generated: 0, max_tokens: null,
    prompt_tokens: 0, prefill_done: 0, reused: null, ctx_used: 2425, drafts_offered: 2336, drafts_accepted: 1741,
    started: null }
const first = { slot: 0, time: 394.5, prompt_tokens: 57, reused: 0, output_tokens: 2369, prompt_ms: 370.4,
    decode_tok_s: 307.0, drafts_offered: 2336, drafts_accepted: 1741 }
const second = { slot: 0, time: 967.1, prompt_tokens: 46710, reused: 0, output_tokens: 199, prompt_ms: 5931.8,
    decode_tok_s: 228.3, drafts_offered: 55, drafts_accepted: 34 }
const best = { prefill: { tok_s: 7182.0 }, decode: { tok_s: 307.0 } }

function reply(slot, live, more) {
    return { code: 200, slots: [Object.assign({}, idleSlot, slot)], metrics: Object.assign({
        engine: { model: "Qwen4-35B-A3B GSQ-RCO IQ3_XXS" }, requests: [first], best, swap: null,
        live: Object.assign({ state: "idle", load: null, queued: 0, phase: null, prefill_tok_s_mean: null }, live) }, more) }
}
const run = (replies, from) => replies.reduce(step, from ?? start())

const working = { is_processing: true, started: 967.1, prompt_tokens: 46710, max_tokens: 1200, drafts_offered: null, drafts_accepted: null }
const idle = reply()
const justBegun = reply({ ...working, state: "prefill", prefill_done: null, ctx_used: 46710 },
    { state: "reading", phase: "reading the prompt", prefill_tok_s_mean: 143.1 })
const reading = reply({ ...working, state: "prefill", prefill_done: 15616, ctx_used: 46710 },
    { state: "reading", phase: "reading the prompt", prefill_tok_s_mean: 7853.1 })
const writing = (generated, tok_s, phase, more) => reply({ ...working, state: "decoding", prefill_done: 46710, reused: 0,
    generated, tok_s, ctx_used: 46710 + generated, ...more }, { state: "generating", phase, prefill_tok_s_mean: 7879.4 })
const ended = reply({ ctx_used: 46908, drafts_offered: 172, drafts_accepted: 113 }, {}, { requests: [second, first] })
const answer = [idle, justBegun, reading, writing(21, 84, "thinking"), writing(101, 252.4, "answering"),
    writing(187, 229.1, "answering", { drafts_offered: 101, drafts_accepted: 68 })]

test("off, starting, unreadable and not Basalt are told apart", () => {
    assert.equal(start().status, "off")
    assert.equal(run([{ code: 0 }]).status, "off")
    assert.equal(run([{ code: 503 }]).status, "loading")
    assert.equal(run([{ code: 401 }]).status, "hidden")
    assert.equal(run([{ code: 404 }]).status, "hidden")
    assert.equal(run([{ code: 200, metrics: null, slots: null }]).status, "hidden")
    assert.equal(run([{ code: 200, metrics: { engine: {} }, slots: [] }]).status, "hidden")
})

test("idle shows the last finished request, also one that was never watched", () => {
    const s = run([idle])
    assert.equal(s.status, "idle")
    assert.equal(s.model, "Qwen4-35B-A3B GSQ-RCO IQ3_XXS")
    assert.deepEqual([s.context, s.contextMax], [2425, 262144])
    assert.deepEqual([s.input, s.cached, s.output, s.unread], [57, 0, 2369, 0])
    assert.equal(s.outputMax, null) // its limit is not in the record
    assert.equal(Math.round(s.readSpeed), 154)
    assert.deepEqual([s.writeSpeed, s.writeBest, s.readBest], [307, 307, 7182])
    assert.deepEqual([s.accepted, s.offered], [1741, 2336])
})

test("a server that has answered nothing yet", () => {
    const s = run([reply({ ctx_used: 0, drafts_offered: null, drafts_accepted: null }, {}, { requests: [], best: {} })])
    assert.deepEqual([s.status, s.context, s.input, s.output, s.writeSpeed, s.writeBest, s.readBest, s.offered],
        ["idle", 0, null, null, null, null, null, null])
})

test("a read that just began does not show the previous request's numbers", () => {
    const s = run([idle, justBegun])
    assert.equal(s.status, "reading")
    assert.deepEqual([s.input, s.unread, s.percent], [46710, 46710, null])
    assert.deepEqual([s.readSpeed, s.writeSpeed, s.cached, s.accepted, s.offered], [null, null, null, null, null])
    assert.deepEqual([s.output, s.outputMax], [0, 1200])
})

test("while reading, progress and speed follow the server", () => {
    const s = run([idle, justBegun, reading])
    assert.deepEqual([s.percent, s.unread, s.input], [33, 46710 - 15616, 46710])
    assert.equal(s.readSpeed, 7853.1)
    assert.equal(s.readBest, 7853.1) // faster than the best finished one
})

test("while writing, the numbers add up", () => {
    const s = run(answer)
    assert.deepEqual([s.status, s.phase], ["writing", "Answering"])
    assert.deepEqual([s.input, s.unread, s.cached, s.output, s.outputMax, s.context], [46710, 0, 0, 187, 1200, 46897])
    assert.deepEqual([s.writeSpeed, s.writeBest, s.readSpeed], [229.1, 307, 7853.1])
    assert.deepEqual([s.accepted, s.offered], [68, 101])
})

test("the first writing speed is not shown: the server has too little to go by", () => {
    assert.equal(run(answer.slice(0, 4)).writeSpeed, null)
    assert.equal(run(answer.slice(0, 5)).writeSpeed, 252.4)
})

test("a read too short to be followed has no speed until the request is done", () => {
    assert.equal(run([idle, writing(30, 100, "thinking")]).readSpeed, null)
})

test("a finished answer gets its exact numbers, and all of its drafts", () => {
    const s = run([ended], run(answer))
    assert.deepEqual([s.status, s.input, s.output, s.outputMax, s.context], ["idle", 46710, 199, 1200, 46908])
    assert.deepEqual([s.accepted, s.offered], [113, 172])
    assert.equal(s.writeSpeed, 228.3)
    assert.equal(Math.round(s.readSpeed), 7875)
})

test("an answer that ended but is not on record yet keeps its numbers", () => {
    const s = run([reply({ ctx_used: 46908 })], run(answer))
    assert.deepEqual([s.status, s.input, s.output, s.writeSpeed], ["idle", 46710, 187, 229.1])
})

test("without a useful limit, the room left is the limit", () => {
    const s = run([reply({ ...working, state: "decoding", prefill_done: 46710, generated: 5, max_tokens: 262136 })])
    assert.equal(s.outputMax, 262144 - 46710)
    assert.equal(run([reply({ ...working, state: "decoding", generated: 5, max_tokens: null })]).outputMax, 262144 - 46710)
})

test("a prompt that was fully cached has no read speed", () => {
    const s = run([reply({}, {}, { requests: [{ ...second, reused: 46710, prompt_ms: 3 }] })])
    assert.equal(s.readSpeed, null)
    assert.equal(s.cached, 46710)
})

test("phases have short names", () => {
    const phase = name => run([writing(5, 1, name)]).phase
    assert.equal(phase("thinking"), "Thinking")
    assert.equal(phase("writing a tool call: search"), "Tool call")
    assert.equal(phase("tool call complete"), "Tool call")
    assert.equal(phase(null), "Writing")
    assert.equal(phase("something new"), "Writing")
})

test("loading, asleep and unloaded; the model stays named", () => {
    const loading = run([{ ...reply({}, { state: "loading", load: { kind: "weights", percent: 42.4 } }), slots: [] }])
    assert.deepEqual([loading.status, loading.percent, loading.context], ["loading", 42, null])
    assert.equal(loading.model, "Qwen4-35B-A3B GSQ-RCO IQ3_XXS")
    assert.equal(run([reply({}, { state: "loading", load: { kind: "wake" } })]).percent, null)
    assert.equal(run([{ ...reply({}, { state: "unloaded" }), slots: [] }]).status, "unloaded")
    assert.equal(run([reply({}, { state: "asleep" })]).status, "asleep")
    assert.equal(run([reply({}, {}, { swap: { phase: "unloading" } })]).status, "loading")
})

test("waiting requests are counted", () => {
    assert.equal(run([reply({}, { queued: 2 })]).waiting, 2)
})

test("a server that stops mid-answer clears everything", () => {
    const s = run([{ code: 0 }], run(answer))
    assert.deepEqual(s, start())
})

test("with several slots, the newest running request is shown, then its record", () => {
    const r = writing(50, 200, "thinking")
    r.slots = [{ ...r.slots[0], id: 0, started: 960, generated: 9 }, { ...r.slots[0], id: 1 }]
    let s = run([r])
    assert.equal(s.output, 50)
    const older = { ...first, time: 960, slot: 0 }
    const done = { ...ended, slots: [{ ...idleSlot, id: 0 }, { ...ended.slots[0], id: 1 }],
        metrics: { ...ended.metrics, requests: [older, { ...second, slot: 1 }] } }
    s = run([done], s)
    assert.deepEqual([s.output, s.context, s.offered], [199, 46908, 172])
})
