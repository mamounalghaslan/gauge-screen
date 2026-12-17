// Turns raw sensor readings into the short number + unit shown inside a dial.

const GIB = 1024 * 1024 * 1024
const MIB = 1024 * 1024

// One decimal below 10, none above, so a value never needs more than 4 characters
// until it reaches four digits.
function short(n) {
    return Math.abs(n) < 9.95 ? n.toFixed(1) : String(Math.round(n))
}

function tokens(n) {
    if (n < 999.5) return String(Math.round(n))
    if (n < 99950) return (n / 1000).toFixed(1) + "k"
    if (n < 999500) return Math.round(n / 1000) + "k"
    return (n / 1e6).toFixed(1) + "M"
}

function format(kind, value) {
    if (value === undefined || value === null || value === "" || !isFinite(Number(value))) {
        return { number: "–", unit: "" }
    }
    const v = Number(value)
    switch (kind) {
    case "percent": return { number: String(Math.round(v)), unit: "%" }
    case "celsius": return { number: String(Math.round(v)), unit: "°C" }
    case "rpm":     return { number: String(Math.round(v)), unit: "RPM" }
    case "watt":    return { number: String(Math.round(v)), unit: "W" }
    case "tokens":  return { number: tokens(v), unit: "" }
    case "speed":   return { number: v < 999.5 ? short(v) : tokens(v), unit: "" }
    case "bytes":   return { number: short(v / GIB), unit: "GiB" }
    case "bytesPerSecond":
        return v >= 1000 * MIB ? { number: short(v / GIB), unit: "GiB/s" }
                               : { number: short(v / MIB), unit: "MiB/s" }
    case "bitsPerSecond":
        return v >= 999.5e6 ? { number: short(v / 1e9), unit: "Gb/s" }
                            : { number: short(v / 1e6), unit: "Mb/s" }
    }
    return { number: String(v), unit: "" }
}

if (typeof module !== "undefined") {
    module.exports = { format }
}
