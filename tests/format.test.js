const test = require("node:test")
const assert = require("node:assert")
const { format } = require("../qml/format.js")

const shown = (kind, v) => { const f = format(kind, v); return f.number + "|" + f.unit }

test("whole-number kinds are rounded", () => {
    assert.equal(shown("percent", 12.6), "13|%")
    assert.equal(shown("celsius", 49.5), "50|°C")
    assert.equal(shown("rpm", 2100), "2100|RPM")
    assert.equal(shown("watt", 30.2), "30|W")
})
test("memory is shown in GiB", () => {
    assert.equal(shown("bytes", 8.25 * 1024 ** 3), "8.3|GiB")
    assert.equal(shown("bytes", 41.2 * 1024 ** 3), "41|GiB")
})
test("rates switch unit before they outgrow the dial", () => {
    assert.equal(shown("bytesPerSecond", 0), "0.0|MiB/s")
    assert.equal(shown("bytesPerSecond", 999 * 1024 ** 2), "999|MiB/s")
    assert.equal(shown("bytesPerSecond", 2 * 1024 ** 3), "2.0|GiB/s")
    assert.equal(shown("bitsPerSecond", 350e6), "350|Mb/s")
    assert.equal(shown("bitsPerSecond", 1.2e9), "1.2|Gb/s")
    assert.equal(shown("bitsPerSecond", 999.9e6), "1.0|Gb/s")
})
test("a missing sensor shows a dash, a zero reading shows zero", () => {
    assert.equal(shown("rpm", undefined), "–|")
    assert.equal(shown("rpm", NaN), "–|")
    assert.equal(shown("rpm", ""), "–|")
    assert.equal(shown("rpm", 0), "0|RPM")
})
test("token counts stay short", () => {
    assert.equal(shown("tokens", 0), "0|")
    assert.equal(shown("tokens", 942), "942|")
    assert.equal(shown("tokens", 6174), "6.2k|")
    assert.equal(shown("tokens", 65536), "65.5k|")
    assert.equal(shown("tokens", 131072), "131k|")
    assert.equal(shown("tokens", 999960), "1.0M|")
    assert.equal(shown("tokens", 1048576), "1.0M|")
    assert.equal(shown("tokens", null), "–|")
})
test("speeds keep a decimal only while slow", () => {
    assert.equal(shown("speed", 8.34), "8.3|")
    assert.equal(shown("speed", 42.4), "42|")
    assert.equal(shown("speed", 3035.5), "3.0k|")
    assert.equal(shown("speed", null), "–|")
})
