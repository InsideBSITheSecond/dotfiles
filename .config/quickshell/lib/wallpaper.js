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
    { id: "github", name: "GitHub", search: true },
]

// Wallpaper collections kept in git repos; `dir` limits one to the folder
// that holds its wallpapers ("" = the whole repo).
const GITHUB_REPOS = [
    { repo: "dharmx/walls", dir: "" },
    { repo: "xZepyx/WallBank", dir: "images" },
    { repo: "D3Ext/aesthetic-wallpapers", dir: "images" },
    { repo: "JaKooLit/Wallpaper-Bank", dir: "wallpapers" },
]
const GITHUB_TTL_MIN = 24 * 60   // how long a repo's file list is reused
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
    return ""
}

// The command that prints one page of a source. Most sources are one URL a
// page; GitHub prints every repo's file list (fetched at most once a
// GITHUB_TTL_MIN, kept under cacheDir/github) and is paged through here.
// $GITHUB_TOKEN, if set, is sent to lift the API's 60 requests an hour.
function sourceCommand(id, query, page, opts, cacheDir) {
    if (id === "github")
        return ["sh", "-c", GITHUB_SH, "sh", String(cacheDir).replace(/\/+$/, "") + "/github",
                String(GITHUB_TTL_MIN)].concat(GITHUB_REPOS.map(r => r.repo))
    return ["curl", "-sfL", "-A", "quickshell-wallpaper", "--max-time", "20",
            sourceUrl(id, query, page, opts)]
}

// $1 cache dir, $2 TTL in minutes, then owner/repo...: prints each repo's
// tree as "@@repo owner/repo" and its JSON. A failed refresh keeps the old
// list; fails only if no repo has a list at all.
const GITHUB_SH = `d=$1 ttl=$2; shift 2; mkdir -p "$d" || exit 1; ok=1
for r; do
  f="$d/$(printf %s "$r" | tr / _).json"
  if [ -z "$(find "$f" -mmin -"$ttl" 2>/dev/null)" ]; then
    curl -sfL -A quickshell-wallpaper --max-time 20 \${GITHUB_TOKEN:+-H "Authorization: Bearer $GITHUB_TOKEN"} \\
      "https://api.github.com/repos/$r/git/trees/HEAD?recursive=1" -o "$f.part" && mv "$f.part" "$f" || rm -f "$f.part"
  fi
  [ -s "$f" ] && { printf '@@repo %s\\n' "$r"; cat "$f"; printf '\\n'; ok=0; }
done
exit $ok`

// The URL of one wallhaven image's details (its search results carry no tags).
function detailsUrl(item) {
    const m = String(item && item.id).match(/^wallhaven-(.+)$/)
    return m ? "https://wallhaven.cc/api/v1/w/" + m[1] : ""
}

// A wallhaven details response → its tag names ([] if unreadable).
function parseDetails(text) {
    try {
        const d = JSON.parse(String(text)).data
        return (d.tags || []).map(t => t.name).filter(Boolean)
    } catch (e) { return [] }
}

// A response → { items, more }: `more` says whether a next page may exist.
// Bad input → no items, no more. `query` is only used by sources searched
// here rather than by the site (GitHub).
function parsePage(id, text, page, query) {
    if (id === "github") return githubPage(text, page, query)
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
            preview: w.path,
            meta: { page: w.url || "", source: w.source || "", size: w.file_size | 0,
                    views: w.views | 0, favorites: w.favorites | 0, category: w.category || "",
                    tags: [] },   // fetched separately: detailsUrl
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
                preview: k.sample_url || url,
                meta: { page: "https://konachan.net/post/show/" + k.id, source: k.source || "",
                        size: (k.jpeg_url ? k.jpeg_file_size || k.file_size : k.file_size) | 0,
                        author: k.author || "", score: k.score | 0,
                        tags: String(k.tags || "").split(/\s+/).filter(Boolean) },
            }
        })
        return { items: items, more: posts.length >= PER_PAGE }
    }
    return { items: [], more: false }
}

// ── GitHub ────────────────────────────────────────────────────

// A `w` px wide copy of an image on the web, from the wsrv.nl resizing
// proxy: repos only hold full-size files (often 5–40 MB).
function resized(url, w) {
    return "https://wsrv.nl/?url=" + encodeURIComponent(url) + "&w=" + (w | 0) + "&output=jpg&q=82"
}

let ghMemo = { text: null, all: [] }

// The output of GITHUB_SH → every image in it, the repos interleaved so a
// page mixes them. Parsed once per output (every page re-reads the same).
function githubItems(text) {
    const t = String(text)
    if (ghMemo.text === t) return ghMemo.all
    const parts = t.split(/^@@repo (\S+)$/m)   // [junk, repo, json, repo, json, …]
    const lists = []
    for (let i = 1; i + 1 < parts.length; i += 2) {
        const repo = parts[i]
        const conf = GITHUB_REPOS.find(r => r.repo === repo) || { repo: repo, dir: "" }
        let tree
        try { tree = JSON.parse(parts[i + 1]).tree } catch (e) { continue }
        const pre = conf.dir ? conf.dir.replace(/\/+$/, "") + "/" : ""
        const name = repo.slice(repo.indexOf("/") + 1)
        const enc = p => p.split("/").map(encodeURIComponent).join("/")
        lists.push((tree || []).filter(f => f && f.type === "blob" && isImage(f.path)
                                         && f.path.startsWith(pre) && !/(^|\/)\./.test(f.path))
            .map(f => {
                const rel = f.path.slice(pre.length)
                const url = "https://raw.githubusercontent.com/" + repo + "/HEAD/" + enc(f.path)
                return {
                    id: "github-" + repo + "/" + f.path, url: url,
                    thumb: resized(url, 640), preview: resized(url, 1920),
                    width: 0, height: 0, detail: repo,
                    file: "github-" + (name + "/" + rel).replace(/[^\w.-]+/g, "_"),
                    meta: { page: "https://github.com/" + repo + "/blob/HEAD/" + enc(f.path),
                            source: "", size: f.size | 0, tags: [name].concat(rel.split("/").slice(0, -1)) },
                    // What a search looks through: repo, folders, file name.
                    words: (repo + "/" + f.path).toLowerCase().replace(/[_\-./]+/g, " "),
                }
            }))
    }
    const all = []
    for (let k = 0; lists.some(l => k < l.length); k++)
        for (const l of lists) if (k < l.length) all.push(l[k])
    ghMemo = { text: t, all: all }
    return all
}

// One page of the GitHub source: the images whose repo, folders or file
// name hold every word of `query`.
function githubPage(text, page, query) {
    const words = String(query || "").toLowerCase().replace(/[_\-./]+/g, " ").split(/\s+/).filter(Boolean)
    const hits = githubItems(text).filter(i => words.every(w => i.words.includes(w)))
    const start = (Math.max(1, page | 0) - 1) * PER_PAGE
    return { items: hits.slice(start, start + PER_PAGE), more: start + PER_PAGE < hits.length }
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

// 2814332 → "2.7 MB".
function humanSize(bytes) {
    const b = bytes | 0
    if (b <= 0) return ""
    if (b < 1024 * 1024) return Math.max(1, Math.round(b / 1024)) + " KB"
    return (b / 1024 / 1024).toFixed(1) + " MB"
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
