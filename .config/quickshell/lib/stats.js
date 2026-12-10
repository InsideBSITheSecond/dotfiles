.pragma library

// Pure parsers and maths for SystemStats. Each takes the raw text of a
// /proc file (or command output) and returns plain numbers.

// /proc/stat first line → { total, idle } jiffies (idle includes iowait)
function cpuSample(text) {
    const nums = String(text).split("\n")[0].trim().split(/\s+/).slice(1).map(v => parseFloat(v) || 0)
    return { total: nums.reduce((a, b) => a + b, 0), idle: (nums[3] || 0) + (nums[4] || 0) }
}

// Busy % between two cpuSamples; null when there is no previous sample.
function cpuPercent(prev, cur) {
    if (!prev || prev.total <= 0) return null
    const dTotal = cur.total - prev.total
    if (dTotal <= 0) return null
    return 100 * (1 - (cur.idle - prev.idle) / dTotal)
}

// /proc/meminfo → { memPct, swapPct, swapTotalKb }; swapPct is 0 with no swap.
function memory(text) {
    const kb = key => {
        const m = String(text).match(new RegExp("^" + key + ":\\s+(\\d+)", "m"))
        return m ? parseInt(m[1]) : 0
    }
    const total = kb("MemTotal"), avail = kb("MemAvailable")
    const swTotal = kb("SwapTotal"), swFree = kb("SwapFree")
    return {
        memPct: total > 0 ? 100 * (1 - avail / total) : 0,
        swapPct: swTotal > 0 ? 100 * (1 - swFree / swTotal) : 0,
        swapTotalKb: swTotal,
    }
}

// /proc/net/route → interface of the default route, or "" if none.
function defaultInterface(text) {
    for (const line of String(text).split("\n").slice(1)) {
        const cols = line.trim().split(/\s+/)
        if (cols.length > 2 && cols[1] === "00000000") return cols[0]
    }
    return ""
}

// Bytes per second between two counter readings taken `seconds` apart.
// Counter resets (interface restarted) read as 0, not a negative rate.
function rate(prevBytes, curBytes, seconds) {
    if (prevBytes === null || seconds <= 0) return 0
    return Math.max(0, (curBytes - prevBytes) / seconds)
}

// `df -P -B1 <mount>` output → used % of that mount, or null.
function diskUsedPercent(text, mount) {
    for (const line of String(text).trim().split("\n").slice(1)) {
        const cols = line.trim().split(/\s+/)
        if (cols[cols.length - 1] === mount) {
            const pct = cols.find(c => /%$/.test(c))
            return pct ? parseInt(pct) : null
        }
    }
    return null
}

// /proc/uptime → seconds, or null.
function uptimeSeconds(text) {
    const s = parseFloat(String(text).trim().split(/\s+/)[0])
    return isNaN(s) ? null : s
}

// Coarse, minute-resolution uptime: "12m", "4h 09m", "2d 3h".
function formatUptime(seconds) {
    const m = Math.floor(seconds / 60) % 60
    const h = Math.floor(seconds / 3600) % 24
    const d = Math.floor(seconds / 86400)
    if (d > 0) return `${d}d ${h}h`
    if (h > 0) return `${h}h ${String(m).padStart(2, "0")}m`
    return `${m}m`
}

// Padded on the right to a fixed width, so the value stays next to its
// label and its neighbours don't shift as it changes (monospace font).
function padded(text, width) {
    return String(text).padEnd(width, " ")
}

function formatRate(bps) {
    if (bps < 1024) return `${bps.toFixed(0)}B/s`
    const kib = bps / 1024
    if (kib < 1024) return `${kib.toFixed(0)}KiB/s`
    return `${(kib / 1024).toFixed(2)}MiB/s`
}
