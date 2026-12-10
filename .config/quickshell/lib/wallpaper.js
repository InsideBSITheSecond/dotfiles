.pragma library

// Pure helpers for Wallpaper.qml.

const IMAGE_EXT = /\.(png|jpe?g|webp|bmp|gif)$/i

function isImage(name) {
    return IMAGE_EXT.test(String(name))
}

// `find` output → the image paths in it, sorted by file name.
function imagesIn(findText) {
    const name = p => p.slice(p.lastIndexOf("/") + 1).toLowerCase()
    const seen = {}
    return String(findText).split("\n").map(l => l.trim())
        .filter(p => p && isImage(p) && !seen[p] && (seen[p] = true))
        .sort((a, b) => name(a) < name(b) ? -1 : name(a) > name(b) ? 1 : 0)
}

// The part of an iw x ih image that covers a sw x sh screen, centred: what
// awww's default "crop" resize shows. As uv { x, y, w, h }, so that
// image uv = (x, y) + screen uv * (w, h).
function coverCrop(iw, ih, sw, sh) {
    if (!(iw > 0 && ih > 0 && sw > 0 && sh > 0)) return { x: 0, y: 0, w: 1, h: 1 }
    const ia = iw / ih, sa = sw / sh
    if (ia > sa) {
        const w = sa / ia
        return { x: (1 - w) / 2, y: 0, w: w, h: 1 }
    }
    const h = ia / sa
    return { x: 0, y: (1 - h) / 2, w: 1, h: h }
}

// `awww query` output → the image the first output shows, or "" if none.
//   DP-2: 1920x1080, scale: 1, currently displaying: image: /path/to/a.png
function displayed(queryText) {
    for (const line of String(queryText).split("\n")) {
        const m = line.match(/currently displaying: image: (.+)$/)
        if (m) return m[1].trim()
    }
    return ""
}

// A random entry of `paths` other than `current` (if there is another).
// `rand` is injectable for tests.
function pickOther(paths, current, rand) {
    const r = rand || Math.random
    const others = paths.filter(p => p !== current)
    const pool = others.length ? others : paths
    if (!pool.length) return ""
    return pool[Math.min(pool.length - 1, Math.floor(r() * pool.length))]
}

// ── Online (wallhaven.cc) ─────────────────────────────────────
// The picker's online source. Nothing is added to the wallpaper folders:
// a pick is downloaded to a cache, and only saving copies it over.

const WALLHAVEN = "https://wallhaven.cc/api/v1/search"

// The search URL for one page. No query → the toplist; SFW only.
function searchUrl(query, page, atleast) {
    const q = String(query || "").trim()
    const args = [
        "categories=111", "purity=100",
        "sorting=" + (q ? "relevance" : "toplist"),
        "page=" + Math.max(1, page | 0),
    ]
    if (q) args.push("q=" + encodeURIComponent(q))
    if (atleast) args.push("atleast=" + atleast)
    return WALLHAVEN + "?" + args.join("&")
}

// A search response → { items: [{ id, url, thumb, resolution, file }], lastPage }.
// `file` is the image's own name (wallhaven-<id>.<ext>). Bad input → no items.
function parseSearch(jsonText) {
    let r
    try { r = JSON.parse(String(jsonText)) } catch (e) { return { items: [], lastPage: 0 } }
    const items = ((r && r.data) || [])
        .filter(w => w && w.path && w.thumbs)
        .map(w => ({
            id: String(w.id),
            url: w.path,
            thumb: w.thumbs.large || w.thumbs.small || w.thumbs.original,
            resolution: w.resolution || "",
            file: w.path.slice(w.path.lastIndexOf("/") + 1),
        }))
    return { items: items, lastPage: (r && r.meta && r.meta.last_page) | 0 }
}

// Where a downloaded item is kept.
function cachePath(cacheDir, item) {
    return String(cacheDir).replace(/\/+$/, "") + "/" + item.file
}

// The "WxH" of the largest screen, as wallhaven's `atleast` wants it.
function atLeast(screens) {
    let w = 0, h = 0
    for (const s of screens || []) { w = Math.max(w, s.width | 0); h = Math.max(h, s.height | 0) }
    return w > 0 && h > 0 ? w + "x" + h : ""
}
