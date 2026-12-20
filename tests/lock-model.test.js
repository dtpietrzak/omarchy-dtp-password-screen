// node tests/lock-model.test.js
const assert = require("assert")
const path = require("path")
const fs = require("fs")
const M = require(path.join(__dirname, "..", "LockModel.js"))

// Caps Lock: the main keyboard wins.
const devices = JSON.stringify({ keyboards: [
  { name: "power-button", capsLock: true, main: false },
  { name: "kbd", capsLock: false, main: true },
] })
assert.strictEqual(M.readCapsLock(devices), false)
assert.strictEqual(M.readCapsLock(JSON.stringify({ keyboards: [{ main: true, capsLock: true }] })), true)
// No main keyboard: any one with Caps Lock on counts.
assert.strictEqual(M.readCapsLock(JSON.stringify({ keyboards: [{ capsLock: false }, { capsLock: true }] })), true)
assert.strictEqual(M.readCapsLock("not json"), false)
assert.strictEqual(M.readCapsLock("{}"), false)

// Caps Lock read off a typed letter.
assert.strictEqual(M.capsFromKey("A", false), true)
assert.strictEqual(M.capsFromKey("a", true), true)
assert.strictEqual(M.capsFromKey("a", false), false)
assert.strictEqual(M.capsFromKey("A", true), false)
assert.strictEqual(M.capsFromKey("1", false), null)
assert.strictEqual(M.capsFromKey("", false), null)
assert.strictEqual(M.capsFromKey("ab", false), null)

// Time patterns.
assert.strictEqual(M.meridiemPattern("h:mm Ap"), "Ap")
assert.strictEqual(M.meridiemPattern("h:mm AP"), "AP")
assert.strictEqual(M.meridiemPattern("ap h:mm"), "ap")
assert.strictEqual(M.meridiemPattern("h:mm a"), "a")
assert.strictEqual(M.meridiemPattern("HH:mm"), "")
assert.strictEqual(M.meridiemPattern("HH'h'mm"), "")
assert.strictEqual(M.meridiemPattern("H 'at' mm"), "")
assert.strictEqual(M.timeWithoutMeridiem("9:03\u202fPM", "PM"), "9:03")
assert.strictEqual(M.timeWithoutMeridiem("PM 9:03", "PM"), "9:03")
assert.strictEqual(M.timeWithoutMeridiem("21:03", ""), "21:03")
assert.strictEqual(M.timeWithoutMeridiem("9:03", "nope"), "9:03")

// Dates lose their year.
assert.strictEqual(M.dateWithoutYear("dddd, MMMM d, yyyy"), "dddd, MMMM d")
assert.strictEqual(M.dateWithoutYear("dddd d. MMMM yyyy"), "dddd d. MMMM")
assert.strictEqual(M.dateWithoutYear("yyyy年M月d日dddd"), "M月d日dddd")
assert.strictEqual(M.dateWithoutYear("yyyy"), "yyyy")

// Battery glyphs.
assert.strictEqual(M.batteryIcon(1, false), "\u{F0079}")
assert.strictEqual(M.batteryIcon(0.05, true), "\u{F089C}")
assert.strictEqual(M.batteryIcon(NaN, false), "\u{F007A}")

// Dots shrink only once they outgrow the field.
assert.strictEqual(M.dotSize(4, 300, 12, 0.7), 12)
const small = M.dotSize(40, 300, 12, 0.7)
assert.ok(small < 12 && Math.abs(40 * small + 39 * small * 0.7 - 300) < 1e-6)
assert.strictEqual(M.dotSize(0, 300, 12, 0.7), 12)

// Every text in the view is plain text, so nothing markup-shaped is rendered.
const view = fs.readFileSync(path.join(__dirname, "..", "LockView.qml"), "utf8")
const texts = view.match(/\n\s*Text \{[\s\S]*?\n\s*\}/g) || []
assert.ok(texts.length > 0)
for (const block of texts) assert.ok(/textFormat: Text\.PlainText/.test(block), "Text without PlainText:\n" + block)

console.log("lock-model: ok")
