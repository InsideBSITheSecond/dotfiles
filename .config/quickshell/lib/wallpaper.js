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

// ── Online sources ────────────────────────────────────────────
// Nothing is added to the wallpaper folders: a pick is downloaded to a
// cache, and only saving copies it over. Every source answers without a key.
//
// An item: { id, url, thumb, width, height, detail, file }. `file` is its
// name in the cache, prefixed with the source; `id` is unique across sources.

const SOURCES = [
    { id: "wallhaven", name: "wallhaven", search: true },
    { id: "konachan", name: "Konachan", search: true },
    { id: "bing", name: "Bing daily", search: false },
    { id: "picsum", name: "Picsum", search: false },
]
const PER_PAGE = 24

function source(id) {
    return SOURCES.find(s => s.id === id) || null
}
// For QML, which cannot see a library's top-level const.
function sources() {
    return SOURCES.slice()
}

// The URL of one page. opts: { atleast: "WxH", ratio: number (0 = any) }.
function sourceUrl(id, query, page, opts) {
    const q = String(query || "").trim()
    const p = Math.max(1, page | 0)
    const o = opts || {}
    if (id === "wallhaven") {
        const args = ["categories=111", "purity=100",
                      "sorting=" + (q ? "relevance" : "toplist"), "page=" + p]
        if (q) args.push("q=" + encodeURIComponent(q))
        if (o.atleast) args.push("atleast=" + o.atleast)
        const r = o.ratio ? commonRatio(o.ratio) : ""
        if (r) args.push("ratios=" + r)
        return "https://wallhaven.cc/api/v1/search?" + args.join("&")
    }
    if (id === "konachan") {
        // konachan.net is the site's safe-only mirror; rating:s for good measure.
        const tags = (q ? q.split(/\s+/).join(" ") + " " : "") + "rating:s"
        return "https://konachan.net/post.json?limit=" + PER_PAGE + "&page=" + p
               + "&tags=" + encodeURIComponent(tags)
    }
    if (id === "bing")    // 16 days at most: idx 0..7, n <= 8
        return "https://www.bing.com/HPImageArchive.aspx?format=js&n=8&idx=" + (p === 1 ? 0 : 7)
    if (id === "picsum")
        return "https://picsum.photos/v2/list?limit=" + PER_PAGE + "&page=" + p
    return ""
}

// A response → { items, more }: `more` says whether a next page may exist.
// Bad input → no items, no more.
function parsePage(id, text, page) {
    let r
    try { r = JSON.parse(String(text)) } catch (e) { return { items: [], more: false } }
    const ext = u => { const m = String(u).match(/\.(jpe?g|png|webp|gif)(?:[?#]|$)/i); return m ? m[1].toLowerCase() : "jpg" }
    const res = (w, h) => w && h ? w + "x" + h : ""
    if (id === "wallhaven") {
        const items = ((r && r.data) || []).filter(w => w && w.path && w.thumbs).map(w => ({
            id: "wallhaven-" + w.id, url: w.path,
            thumb: w.thumbs.large || w.thumbs.small || w.thumbs.original,
            width: w.dimension_x | 0, height: w.dimension_y | 0,
            detail: w.resolution || res(w.dimension_x, w.dimension_y),
            file: w.path.slice(w.path.lastIndexOf("/") + 1),
        }))
        const last = (r && r.meta && r.meta.last_page) | 0
        return { items: items, more: (page | 0) < last }
    }
    if (id === "konachan") {
        const posts = Array.isArray(r) ? r : []
        const items = posts.filter(k => k && k.rating === "s" && (k.jpeg_url || k.file_url)).map(k => {
            const url = k.jpeg_url || k.file_url
            return {
                id: "konachan-" + k.id, url: url, thumb: k.sample_url || k.preview_url,
                width: k.width | 0, height: k.height | 0, detail: res(k.width, k.height),
                file: "konachan-" + k.id + "." + ext(url),
            }
        })
        return { items: items, more: posts.length >= PER_PAGE }
    }
    if (id === "bing") {
        const items = ((r && r.images) || []).filter(b => b && b.urlbase).map(b => {
            const m = String(b.urlbase).match(/OHR\.([A-Za-z0-9]+)/)
            const name = m ? m[1] : String(b.startdate || b.hsh || "image")
            return {
                id: "bing-" + name, url: "https://www.bing.com" + b.urlbase + "_UHD.jpg",
                thumb: "https://www.bing.com" + b.urlbase + "_1920x1080.jpg",
                // `title` is often just "Info"; the caption is in `copyright`.
                width: 3840, height: 2160,
                detail: String(b.copyright || b.title || "").replace(/\s*\(©[^)]*\)\s*$/, ""),
                file: "bing-" + name + ".jpg",
            }
        })
        return { items: items, more: (page | 0) < 2 && items.length > 0 }
    }
    if (id === "picsum") {
        const list = Array.isArray(r) ? r : []
        const items = list.filter(p => p && p.id !== undefined && p.download_url).map(p => ({
            id: "picsum-" + p.id, url: p.download_url,
            thumb: "https://picsum.photos/id/" + p.id + "/640/360",
            width: p.width | 0, height: p.height | 0,
            detail: (p.author ? p.author + " · " : "") + res(p.width, p.height),
            file: "picsum-" + p.id + ".jpg",
        }))
        return { items: items, more: list.length >= PER_PAGE }
    }
    return { items: [], more: false }
}

// ── Aspect ratio ──────────────────────────────────────────────

const COMMON = [[16, 9], [16, 10], [21, 9], [32, 9], [48, 9], [4, 3], [5, 4], [3, 2],
                [9, 16], [10, 16], [9, 18]]

// The common ratio ("16x9") within 2 % of `ratio`, or "".
function commonRatio(ratio) {
    for (const [a, b] of COMMON)
        if (Math.abs(a / b - ratio) / ratio < 0.02) return a + "x" + b
    return ""
}

// "16:9" for the picker's label: the common name, else the reduced fraction.
function ratioLabel(w, h) {
    if (!(w > 0 && h > 0)) return ""
    const c = commonRatio(w / h)
    if (c) return c.replace("x", ":")
    const gcd = (a, b) => b ? gcd(b, a % b) : a
    const g = gcd(w, h)
    return (w / g) + ":" + (h / g)
}

// Whether an item has (about) the screen's shape. Unknown sizes pass.
function fitsRatio(item, ratio, tolerance) {
    if (!ratio || !(item.width > 0 && item.height > 0)) return true
    return Math.abs(item.width / item.height - ratio) / ratio <= (tolerance || 0.04)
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

// ── Progress ──────────────────────────────────────────────────

// The last percentage in a chunk of curl's -# meter, as 0..1; -1 if none
// (the size is unknown, or the chunk is something else).
function curlProgress(chunk) {
    const all = String(chunk).match(/(\d{1,3}(?:\.\d)?)%/g)
    if (!all) return -1
    return Math.min(1, parseFloat(all[all.length - 1]) / 100)
}

// A wallfx.py stderr line "@progress 0.42 tracing outline" → { value, label },
// or null for any other line.
function wallfxProgress(line) {
    const m = String(line).match(/^@progress\s+([0-9.]+)(?:\s+(.*))?$/)
    return m ? { value: Math.max(0, Math.min(1, parseFloat(m[1]))), label: (m[2] || "").trim() } : null
}
