const test = require("node:test")
const assert = require("node:assert")
const { start, step, modelName } = require("../qml/llm.js")

// A slot as llama.cpp b13112 reports it; numbers below were recorded from a real run.
function slot(busy, task, tokens, processed, cache, decoded, limit, more) {
    return Object.assign({ id: 0, n_ctx: 8192, is_processing: busy, id_task: task, n_prompt_tokens: tokens,
        n_prompt_tokens_processed: processed, n_prompt_tokens_cache: cache,
        next_token: [{ n_decoded: decoded }], params: { n_predict: limit } }, more)
}
const fresh = { id: 0, n_ctx: 8192, is_processing: false }
function run(polls, from) {
    return polls.reduce((state, [at, code, ...slots]) => step(state, { code, slots }, at), from ?? start())
}
const longPrompt = [
    [0.0, 200, fresh],
    [0.2, 200, slot(true, 2, 2048, 0, 0, 0, 60)], [0.4, 200, slot(true, 2, 4096, 2048, 0, 0, 60)],
    [1.0, 200, slot(true, 2, 5658, 4096, 0, 0, 60)], [1.8, 200, slot(true, 2, 6170, 5658, 0, 0, 60)],
    [2.0, 200, slot(true, 2, 6174, 6170, 0, 0, 60)], [2.22, 200, slot(true, 2, 6190, 6174, 0, 16, 60)],
    [2.42, 200, slot(true, 2, 6206, 6174, 0, 32, 60)], [2.62, 200, slot(true, 2, 6223, 6174, 0, 49, 60)]]
const ended = [2.82, 200, slot(false, 2, 6233, 0, 0, 0, 60)]

test("off, loading, unreadable and idle are told apart", () => {
    assert.equal(start().status, "off")
    assert.equal(run([[0, 0]]).status, "off")
    assert.equal(run([[0, 503]]).status, "loading")
    assert.equal(run([[0, 501]]).status, "hidden")
    assert.equal(run([[0, 401]]).status, "hidden")
    const idle = run([[0, 200, fresh]])
    assert.equal(idle.status, "idle")
    assert.equal(idle.contextMax, 8192)
    assert.equal(idle.context, 0)
    assert.equal(idle.output, null)
})

test("while reading, input grows and nothing is written yet", () => {
    const s = run(longPrompt.slice(0, 4))
    assert.equal(s.status, "reading")
    assert.equal(s.input, 4096)
    assert.equal(s.output, 0)
    assert.equal(s.context, 5658)
})

test("while writing, the numbers add up", () => {
    const s = run(longPrompt)
    assert.equal(s.status, "writing")
    assert.deepEqual([s.input, s.cached, s.output, s.outputMax, s.context], [6174, 0, 49, 60, 6223])
    assert.ok(s.writeSpeed > 70 && s.writeSpeed < 95, "write " + s.writeSpeed) // server said 83
    assert.ok(s.readSpeed > 2400 && s.readSpeed < 4000, "read " + s.readSpeed) // server said 3036
})

test("the finished answer stays up, with its exact final length", () => {
    const s = run([...longPrompt, ended, [3.3, 200, ended[2]]])
    assert.equal(s.status, "idle")
    assert.deepEqual([s.input, s.output, s.outputMax, s.context], [6174, 60, 60, 6233])
    assert.ok(s.writeSpeed > 70 && s.writeSpeed < 95)
})

test("a follow-up reuses the prompt; without a limit the room left is the limit", () => {
    const before = run([...longPrompt, ended])
    const s = run([[9.2, 200, slot(true, 81, 6201, 19, 6170, 12, -1)], [9.4, 200, slot(true, 81, 6219, 19, 6170, 30, -1)]], before)
    assert.deepEqual([s.input, s.cached, s.output, s.outputMax], [6189, 6170, 30, 8192 - 6189])
    assert.equal(s.readSpeed, null) // over before it could be timed
    assert.equal(s.readBest, before.readBest)
    assert.ok(s.writeSpeed > 85 && s.writeSpeed < 95)
})

test("a limit larger than the room left is cut down to it", () => {
    const s = run([[0, 200, slot(true, 1, 8010, 8000, 0, 10, 5000)]])
    assert.equal(s.outputMax, 192)
})

test("an answer that came and went between two polls is not mistaken for the last one", () => {
    const s = run([[9, 200, slot(false, 90, 500, 0, 0, 0, 60)]], run([...longPrompt, ended]))
    assert.equal(s.status, "idle")
    assert.equal(s.context, 500)
    assert.deepEqual([s.input, s.output, s.cached], [null, null, null])
})

test("a new answer does not inherit the old one's speed", () => {
    const s = run([[9.2, 200, slot(true, 81, 6201, 19, 6170, 12, -1)]], run([...longPrompt, ended]))
    assert.equal(s.writeSpeed, null)
    assert.ok(s.writeBest > 70)
})

test("a server that stops mid-answer clears everything, records too", () => {
    const s = run([[2.9, 0]], run(longPrompt))
    assert.equal(s.status, "off")
    for (const key of ["context", "contextMax", "input", "output", "writeSpeed", "writeBest", "readBest"]) {
        assert.equal(s[key], null, key)
    }
})

test("with several slots, the busy one is shown, then kept once it ends", () => {
    const other = Object.assign({}, fresh, { id: 0 })
    const busy = slot(true, 5, 150, 100, 0, 50, 200, { id: 3 })
    let s = run([[0, 200, other, busy]])
    assert.equal(s.output, 50)
    s = run([[0.5, 200, other, slot(false, 5, 160, 0, 0, 0, 200, { id: 3 })]], s)
    assert.deepEqual([s.status, s.input, s.output], ["idle", 100, 61])
})

test("odd replies do not break it", () => {
    assert.equal(run([[0, 200]]).status, "hidden")
    assert.equal(step(start(), { code: 200, slots: "nonsense" }, 0).status, "hidden")
    assert.equal(run([[0, 200, { id: 0, n_ctx: 4096, is_processing: true }]]).contextMax, 4096)
})

test("model names are shortened to something readable", () => {
    assert.equal(modelName({ model_alias: "qwen4-35b-a3b", model_path: "/x/y.gguf" }), "qwen4-35b-a3b")
    assert.equal(modelName({ model_alias: "/a/b/LFM2.5-350M-Q8_0.gguf" }), "LFM2.5-350M-Q8_0")
    assert.equal(modelName({ model_path: "/a/Big-Q4-00001-of-00002.gguf" }), "Big-Q4")
    assert.equal(modelName({}), "")
})
