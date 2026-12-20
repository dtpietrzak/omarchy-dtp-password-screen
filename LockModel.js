// Qt-free helpers for the lock screen, so node can test them
// (node tests/lock-model.test.js).

// hyprctl devices -j lists every input that Hyprland calls a keyboard: power
// buttons, lid switches and headphone jacks included. The main keyboard is the
// one being typed on. Without one, a keyboard that reports Caps Lock on is
// trusted, since Caps Lock is shared across the seat.
function readCapsLock(json) {
  var data
  try {
    data = JSON.parse(String(json || ""))
  } catch (e) {
    return false
  }
  var keyboards = data && Array.isArray(data.keyboards) ? data.keyboards : []
  for (var i = 0; i < keyboards.length; i++) {
    if (keyboards[i] && keyboards[i].main === true) return keyboards[i].capsLock === true
  }
  return keyboards.some(function(k) { return k && k.capsLock === true })
}

// A typed letter shows the Caps Lock state: an upper-case letter typed without
// Shift, or a lower-case one typed with it, means Caps Lock is on. Anything that
// is not a letter says nothing, so null.
function capsFromKey(text, shift) {
  var t = String(text || "")
  if (t.length !== 1) return null
  var upper = t.toUpperCase()
  var lower = t.toLowerCase()
  if (upper === lower) return null
  return (t === upper) !== !!shift
}

// The AM/PM marker in a locale's time pattern (Qt writes it AP, Ap, ap or a),
// or "" for a 24-hour pattern. Quoted literals are skipped.
function meridiemPattern(pattern) {
  var unquoted = String(pattern || "").replace(/'[^']*'/g, "")
  var match = unquoted.match(/[Aa][Pp]?/)
  return match ? match[0] : ""
}

// The formatted time without its AM/PM marker, so the marker can sit smaller
// beside the digits. The time is formatted with the whole pattern first, which
// keeps the hour on the 12-hour clock.
function timeWithoutMeridiem(fullText, meridiemText) {
  var full = String(fullText || "")
  var marker = String(meridiemText || "")
  if (!marker) return full
  var at = full.indexOf(marker)
  if (at < 0) return full
  return (full.substring(0, at) + full.substring(at + marker.length)).replace(/\s+/g, " ").trim()
}

// The locale's long date pattern without the year, which a lock screen has no
// use for: "dddd, MMMM d, yyyy" becomes "dddd, MMMM d".
function dateWithoutYear(pattern) {
  var p = String(pattern || "dddd d MMMM")
  var stripped = p.replace(/[\s,./-]*y+[年.]?/g, "").replace(/[\s,./-]+$/, "").trim()
  return stripped.length > 0 ? stripped : p
}

var CHARGING_ICONS = ["\u{F089C}", "\u{F0086}", "\u{F0087}", "\u{F0088}", "\u{F089D}", "\u{F0089}", "\u{F089E}", "\u{F008A}", "\u{F008B}", "\u{F0085}"]
var BATTERY_ICONS = ["\u{F007A}", "\u{F007B}", "\u{F007C}", "\u{F007D}", "\u{F007E}", "\u{F007F}", "\u{F0080}", "\u{F0081}", "\u{F0082}", "\u{F0079}"]

function batteryIcon(fraction, charging) {
  var f = Number(fraction)
  if (!isFinite(f)) f = 0
  var index = Math.max(0, Math.min(9, Math.floor(f * 10)))
  return charging ? CHARGING_ICONS[index] : BATTERY_ICONS[index]
}

// How big each password dot is: full size until the row would outgrow the
// field, then shrunk so every keystroke stays visible.
function dotSize(count, available, full, gapRatio) {
  var n = Math.max(0, Math.floor(Number(count) || 0))
  var size = Math.max(1, Number(full) || 1)
  if (n === 0) return size
  var ratio = Number(gapRatio) >= 0 ? Number(gapRatio) : 0.6
  var needed = n * size + (n - 1) * size * ratio
  var room = Math.max(1, Number(available) || 1)
  if (needed <= room) return size
  return Math.max(1, room / (n + (n - 1) * ratio))
}

if (typeof module !== "undefined") {
  module.exports = { readCapsLock, capsFromKey, meridiemPattern, timeWithoutMeridiem, dateWithoutYear, batteryIcon, dotSize }
}
