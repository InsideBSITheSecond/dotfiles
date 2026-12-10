.pragma library

// Pure helpers for MediaWidget. Players are anything with `dbusName` and
// `isPlaying`, so these run against plain objects in tests.

// The player the widget shows: the focused one while it exists, otherwise
// whatever is playing, otherwise the first one. null when there are none.
function pickPlayer(players, focusId) {
    const list = players || []
    return list.find(p => p.dbusName === focusId)
        || list.find(p => p.isPlaying)
        || list[0]
        || null
}

// The player after `current` in the list, wrapping; for cycling by hand.
function nextPlayer(players, current, step) {
    const list = players || []
    if (list.length === 0) return null
    const i = list.indexOf(current)
    const n = list.length
    return list[((i < 0 ? 0 : i + step) % n + n) % n]
}

// Seconds → "m:ss", or "h:mm:ss" from an hour up.
function formatTime(seconds) {
    const s = Math.max(0, Math.floor(seconds || 0))
    const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60
    const ss = String(s % 60).padStart(2, "0")
    return h > 0 ? `${h}:${String(m).padStart(2, "0")}:${ss}` : `${m}:${ss}`
}

// One line for the bar: "Title — Artist", degrading to whatever is known.
function trackLabel(title, artist, fallback) {
    const t = (title || "").trim(), a = (artist || "").trim()
    if (t && a) return `${t} — ${a}`
    return t || a || fallback || ""
}

// Whether a track length is usable. Live streams report 0 or an absurd
// sentinel (browsers send ~int64 max microseconds), so cap at ~11 days.
function hasLength(length) {
    return length > 0 && length < 1e6
}

// 0..1 progress, clamped; 0 when the length is unknown.
function progress(position, length) {
    if (!hasLength(length)) return 0
    return Math.max(0, Math.min(1, position / length))
}
