import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "lib/wallpaper.js" as Wall

// The wallpaper switcher: a picker, and the transition between wallpapers.
//
// awww stays the wallpaper. The shell only paints during a change, in a layer
// ABOVE awww and below the windows (Bottom), and hands over without a seam:
//   1. the new image's outline map is fetched from scripts/wallfx.py (cached;
//      a new image takes ~8 s the first time, so warm the folder once);
//   2. both images load; the overlay fades in at t = 0, where the shader
//      renders exactly the old wallpaper, so the fade cannot be seen;
//   3. the shader runs to t = 1, which is exactly the new wallpaper;
//   4. awww switches underneath, instantly, while it is still covered (at
//      the end rather than the start, so an animated GIF starts on the frame
//      the overlay ends on);
//   5. once awww has it, the overlay fades out and drops its textures.
// If loading fails, awww changes on its own with a plain fade.
//
// IPC:  qs ipc call wallpaper toggle | set PATH | random | current
//                             | online SOURCE QUERY | save
// Keys: SUPER+W opens the picker, SUPER+SHIFT+W picks at random.
//
// Online: Tab in the picker cycles Local → wallhaven → Konachan → GitHub
// (SFW, no keys; `/` searches). GitHub is a few wallpaper repos (see
// GITHUB_REPOS in lib/wallpaper.js), searched by folder and file name, their
// file lists refreshed daily; thumbnails come resized from wsrv.nl, and their
// sizes are unknown, so the shape filter lets them all through. `f` toggles
// keeping only images of the focused screen's shape; ↑ opens a large preview
// with tags and details. A pick is
// downloaded to `cacheDir` only; it joins the folders only when saved (`s`,
// or `ipc call … save`). Downloads and transition prep show a progress bar.
//
// Setup: awww-daemon runs from hypr/autostart. The picker lists the images
// (and GIFs) under `folders`, subfolders included; $WALLPAPER_DIR replaces
// them. Build every outline map once, which also fetches the Python deps and
// the ~220 MB model:
//   ~/.config/quickshell/scripts/wallfx.py warm ~/Pictures/Wallpapers
// After editing shaders/wallfx.frag, recompile it (command in its header).
Scope {
    id: root

    // ── Settings ──────────────────────────────────────────────
    property list<string> folders: Quickshell.env("WALLPAPER_DIR")
        ? [Quickshell.env("WALLPAPER_DIR")]
        : [Quickshell.env("HOME") + "/Pictures/Wallpapers", Quickshell.env("HOME") + "/Videos/wallpapers"]
    property int outlineMs: 2400
    property int bloomMs: 1500
    property int fadeMs: 120
    property int mapTimeoutMs: 20000   // past this, play the bloom instead
    property real lineWidth: 2.0
    readonly property color ink: Qt.tint(Theme.accent, "#a0ffffff")

    // ── State ─────────────────────────────────────────────────
    property string current: ""        // what awww shows
    property bool pickerOpen: false
    readonly property bool busy: d.phase !== "idle"
    property var paths: []             // every wallpaper under `folders`

    // ── Online sources ────────────────────────────────────────
    // Picks are downloaded here, never into `folders`; `s` in the picker
    // (or `ipc call wallpaper save`) copies one into folders[0].
    property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache")
                              + "/quickshell/wallpapers/online"
    property bool fitScreen: true      // only images of the focused screen's shape
    readonly property var sources: [{ id: "local", name: "Local", search: false }].concat(Wall.sources())
    property string sourceId: "local"  // the picker's source
    readonly property bool online: sourceId !== "local"
    readonly property var sourceInfo: sources.find(s => s.id === sourceId) ?? sources[0]
    readonly property var focusedScreen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name)
                                         ?? Quickshell.screens[0]
    readonly property real screenRatio: focusedScreen && focusedScreen.height > 0
                                        ? focusedScreen.width / focusedScreen.height : 0
    property string query: ""
    property var found: []             // parsed results, every page so far
    property int page: 0
    property bool hasMore: true
    property string status: ""
    property var stash: ({})           // per source: { query, found, page, hasMore }
    readonly property var entries: online
        ? found.filter(i => !fitScreen || Wall.fitsRatio(i, screenRatio))
               .map(i => ({ id: i.id, path: Wall.cachePath(cacheDir, i), thumb: i.thumb, name: i.file,
                            detail: i.detail, url: i.url, preview: i.preview, meta: i.meta,
                            source: sourceInfo.name }))
        : paths.map(p => ({ id: p, path: p, thumb: "file://" + p, name: p.slice(p.lastIndexOf("/") + 1),
                            detail: "", url: "", preview: "file://" + p, meta: null, source: "Local" }))
    // wallhaven tags by item id, fetched when an image is previewed.
    property var tagCache: ({})
    function wantDetails(entry) {
        if (!entry || root.tagCache[entry.id] !== undefined) return
        const u = Wall.detailsUrl(entry)
        if (u) details.fetch(entry.id, u)
    }

    // What is in progress, for the bars: { label, value } (value < 0: unknown).
    readonly property var task: downloader.running && downloader.job
        ? { label: "Downloading " + downloader.job.entry.name, value: downloader.pct }
        : d.phase === "mapping"
        ? { label: "Preparing the transition · " + (mapper.stage || "starting"), value: mapper.pct }
        : null
    readonly property var warming: warmer.running && warmer.label ? { label: warmer.label, value: warmer.pct } : null

    function search(q) {
        root.query = root.sourceInfo.search ? String(q || "").trim() : ""
        root.found = []
        root.page = 0
        root.hasMore = true
        // A page still coming in is for the old query: stop it, then start.
        if (searcher.running) { searcher.again = true; searcher.running = false }
        else root.more(false)
    }
    // `auto`: topping up a page the ratio filter thinned out (at most 5 in a row).
    function more(auto) {
        if (!root.online || searcher.running || !root.hasMore) return
        if (!auto) searcher.fill = 0
        searcher.src = root.sourceId
        searcher.q = root.query
        searcher.pageNo = root.page + 1
        searcher.command = Wall.sourceCommand(root.sourceId, root.query, root.page + 1,
            { atleast: Wall.atLeast(Quickshell.screens), ratio: root.fitScreen ? root.screenRatio : 0 },
            root.cacheDir)
        root.status = "Searching " + root.sourceInfo.name + "…"
        searcher.running = true
    }
    function setSource(id) {
        if (id === root.sourceId || !root.sources.some(s => s.id === id)) return
        if (root.online)
            root.stash[root.sourceId] = { query: root.query, found: root.found, page: root.page, hasMore: root.hasMore }
        if (searcher.running) { searcher.again = false; searcher.running = false }
        root.sourceId = id
        root.status = ""
        if (!root.online) return
        const s = root.stash[id]
        if (s) { root.query = s.query; root.found = s.found; root.page = s.page; root.hasMore = s.hasMore }
        else root.search(root.query)
    }
    function cycleSource(step) {
        const i = root.sources.findIndex(s => s.id === root.sourceId)
        const n = root.sources.length
        root.setSource(root.sources[((i + step) % n + n) % n].id)
    }
    // The filter is applied here, and by wallhaven itself: its pages change.
    function toggleFit() {
        root.fitScreen = !root.fitScreen
        delete root.stash["wallhaven"]
        if (root.sourceId === "wallhaven") root.search(root.query)
        else if (root.online && root.fitScreen) root.topUp()
    }
    function topUp() {
        if (root.entries.length < 12 && root.hasMore && searcher.fill < 5) {
            searcher.fill++
            Qt.callLater(() => root.more(true))
        }
    }
    // Local entries are already files: apply at once. Online ones download first.
    function pick(entry) {
        if (!entry.url) { root.pickerOpen = false; root.set(entry.path); return }
        downloader.fetch(entry, "apply")
    }
    function save(entry) {
        if (!entry || !entry.url) return
        downloader.fetch(entry, "save")
    }

    function set(path) {
        if (!path) return
        if (root.busy) { d.pending = path; return }
        if (path === root.current) return
        d.gen++
        d.t0 = Date.now()
        d.newPath = path
        d.oldPath = root.current
        d.mapPath = ""
        if (!d.oldPath) { d.plainSwap(); return }
        d.phase = "mapping"
        mapTimeout.restart()
        // One cut-out at a time: one left over from a timed-out change
        // starts this one when it exits.
        if (!mapper.running) mapper.start(path)
    }
    function random() { root.set(Wall.pickOther(root.paths, root.current)) }

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { if (!root.pickerOpen) scan.running = true; root.pickerOpen = !root.pickerOpen }
        function set(path: string): void { root.set(path) }
        function random(): void { root.random() }
        function current(): string { return root.current }
        // Open the picker on a source's results: wallhaven | konachan |
        // github; an empty query gives the source's top or latest images.
        function online(source: string, query: string): void {
            root.setSource(source || "wallhaven")
            if (root.online) root.search(query)
            if (!root.pickerOpen) { scan.running = true; root.pickerOpen = true }
        }
        // Keep the current wallpaper if it came from online.
        function save(): void {
            if (!root.current.startsWith(root.cacheDir + "/")) return
            saver.save(root.current)
        }
    }

    // One page of results; stale pages (the query changed) are dropped.
    Process {
        id: searcher
        property string src: ""
        property string q: ""
        property int pageNo: 0
        property bool again: false
        property int fill: 0
        readonly property bool current: src === root.sourceId && q === root.query
        stdout: StdioCollector {
            onStreamFinished: {
                if (!searcher.current || !text) return   // stale, or curl failed: onExited says so
                const r = Wall.parsePage(searcher.src, text, searcher.pageNo, searcher.q)
                const have = {}
                for (const i of root.found) have[i.id] = true
                root.found = root.found.concat(r.items.filter(i => !have[i.id]))
                root.page = searcher.pageNo
                root.hasMore = r.more
                const name = root.sourceInfo.name
                root.status = root.entries.length ? ""
                    : !root.found.length ? (r.items.length || r.more ? name + " sent something odd" : "Nothing found")
                    : root.hasMore ? "" : "Nothing of this screen's shape (f shows all)"
                root.topUp()
            }
        }
        onExited: code => {
            if (again) { again = false; Qt.callLater(() => root.more(false)); return }
            if (code !== 0 && searcher.current)
                root.status = code === 22 ? root.sourceInfo.name + " refused (rate limited?)"
                                          : "Can't reach " + root.sourceInfo.name
        }
    }

    // One wallhaven image's tags; a request made meanwhile waits (latest only).
    Process {
        id: details
        property string wid: ""
        property var next: null
        function fetch(id, url) {
            if (running) { next = { id: id, url: url }; return }
            wid = id
            command = ["curl", "-sfL", "-A", "quickshell-wallpaper", "--max-time", "15", url]
            running = true
        }
        stdout: StdioCollector {
            onStreamFinished: {
                if (!text) return
                const c = Object.assign({}, root.tagCache)
                c[details.wid] = Wall.parseDetails(text)
                root.tagCache = c
            }
        }
        onExited: if (next) { const n = next; next = null; Qt.callLater(() => details.fetch(n.id, n.url)) }
    }

    // Downloads one image into the cache (skipped if it is already there),
    // then applies or saves it. A request made meanwhile waits its turn;
    // only the latest one waits.
    Process {
        id: downloader
        property var job: null
        property var queued: null
        property real pct: -1
        function fetch(entry, action) {
            const j = { entry: entry, action: action }
            if (running) { queued = j; return }
            job = j
            pct = -1
            // curl's -# meter goes to stderr, in \r-separated steps.
            command = ["sh", "-c",
                '[ -s "$2" ] || { mkdir -p "${2%/*}" && curl -fSL -# -A quickshell-wallpaper --max-time 180 -o "$2.part" "$1" && mv "$2.part" "$2"; } || { rm -f "$2.part"; exit 1; }',
                "sh", entry.url, entry.path]
            root.status = ""
            running = true
        }
        stderr: SplitParser {
            splitMarker: "\r"
            onRead: data => { const v = Wall.curlProgress(data); if (v >= 0) downloader.pct = v }
        }
        onExited: code => {
            const j = job
            job = null
            if (code !== 0) root.status = "Download failed: " + j.entry.name
            else if (j.action === "save") saver.save(j.entry.path)
            else { root.status = ""; root.pickerOpen = false; root.set(j.entry.path) }
            if (queued) { const q = queued; queued = null; fetch(q.entry, q.action) }
        }
    }

    // Copies a cached image into the first wallpaper folder (never overwrites).
    Process {
        id: saver
        property string file: ""
        function save(path) {
            if (running) return
            file = path
            command = ["sh", "-c", 'mkdir -p "$2" && cp -n "$1" "$2/"', "sh", path, root.folders[0]]
            running = true
        }
        onExited: code => {
            root.status = code === 0 ? "Saved to " + root.folders[0] : "Couldn't save to " + root.folders[0]
            if (code === 0) scan.running = true
        }
    }

    // Rescanned whenever the picker opens.
    Process {
        id: scan
        running: true
        command: ["find", "-L"].concat(root.folders).concat(["-maxdepth", "3", "-type", "f"])
        stdout: StdioCollector {
            onStreamFinished: {
                root.paths = Wall.imagesIn(text)
                if (!warmer.running) warmer.running = true
            }
        }
    }
    // Cut out new wallpapers in the background, at low priority, so that a
    // change never has to wait for (or burn the CPU on) BiRefNet.
    Process {
        id: warmer
        property real pct: -1
        property string label: ""
        command: ["nice", "-n", "19", Quickshell.shellDir + "/scripts/wallfx.py", "warm"].concat(root.folders)
        onRunningChanged: { pct = -1; label = "" }
        stderr: SplitParser {
            onRead: data => {
                const p = Wall.wallfxProgress(data)
                if (p) { warmer.pct = p.value; warmer.label = p.label }
            }
        }
    }

    LazyLoader {
        active: root.pickerOpen
        WallpaperPicker {
            entries: root.entries
            folders: root.folders
            current: root.current
            sources: root.sources
            sourceId: root.sourceId
            searchable: root.sourceInfo.search
            fitScreen: root.fitScreen
            ratioLabel: root.focusedScreen ? Wall.ratioLabel(root.focusedScreen.width, root.focusedScreen.height) : ""
            query: root.query
            status: root.status
            task: root.task ?? root.warming
            tagCache: root.tagCache
            onDetailsWanted: entry => root.wantDetails(entry)
            screen: root.focusedScreen
            onChosen: entry => root.pick(entry)
            onSaveWanted: entry => root.save(entry)
            onSourceWanted: id => root.setSource(id)
            onSourceCycled: step => root.cycleSource(step)
            onFitToggled: root.toggleFit()
            onSearched: q => root.search(q)
            onMoreWanted: root.more(false)
            onDismissed: { root.pickerOpen = false; root.status = "" }
        }
    }

    // With the picker closed, a download or transition prep still shows.
    LazyLoader {
        active: !root.pickerOpen && root.task !== null
        PanelWindow {
            screen: root.focusedScreen
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell:wallpaper-progress"
            exclusionMode: ExclusionMode.Ignore
            anchors { bottom: true }
            margins.bottom: 24
            implicitWidth: 380
            implicitHeight: toast.height
            mask: Region {}
            Rectangle {
                id: toast
                width: parent.width
                height: 44
                radius: Theme.islandRadius
                color: Theme.transparentize(Theme.panel, 0.08)
                border.color: Theme.transparentize(Theme.text, 0.85)
                Text {
                    anchors { left: parent.left; right: pctText.left; top: parent.top; margins: 10; topMargin: 8 }
                    text: root.task?.label ?? ""
                    elide: Text.ElideMiddle
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                }
                Text {
                    id: pctText
                    anchors { right: parent.right; top: parent.top; margins: 10; topMargin: 8 }
                    text: (root.task?.value ?? -1) >= 0 ? Math.round(root.task.value * 100) + "%" : ""
                    color: Theme.subtext
                    font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                }
                ProgressLine {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10; bottomMargin: 9 }
                    value: root.task?.value ?? -1
                }
            }
        }
    }

    // ── One change ────────────────────────────────────────────
    QtObject {
        id: d
        // idle → mapping → loading → fadein → run → swap → fadeout → idle
        property string phase: "idle"
        property int gen: 0
        property string oldPath: ""
        property string newPath: ""
        property string mapPath: ""
        property string pending: ""
        property real t: 0
        property real fade: 0
        property real seed: 0
        property double t0: 0
        readonly property bool outline: mapPath !== ""
        // Every screen decodes at this size, so each file is decoded once
        // (the pixmap cache shares it) rather than once per screen.
        readonly property size decodeSize: {
            let w = 1, h = 1
            for (const s of Quickshell.screens) {
                w = Math.max(w, Math.ceil(s.width * s.devicePixelRatio))
                h = Math.max(h, Math.ceil(s.height * s.devicePixelRatio))
            }
            return Qt.size(w, h)
        }

        function load() {
            mapTimeout.stop()
            d.seed = Math.random() * 100
            d.phase = "loading"
            loadTimeout.restart()
            d.checkReady()
        }
        // The images start decoding while the map is looked up, so they may
        // be ready before the loading phase is.
        function checkReady() {
            if (d.phase !== "loading") return
            const wins = overlays.instances
            if (wins.some(w => w.failed)) { d.plainSwap(); return }
            if (wins.length < Quickshell.screens.length || !wins.every(w => w.loaded)) return
            loadTimeout.stop()
            console.info(`wallpaper: ${d.outline ? "outline" : "bloom"} ready in ${Date.now() - d.t0} ms`)
            d.phase = "fadein"
            fadeIn.restart()
        }
        function plainSwap() {
            Quickshell.execDetached(["awww", "img", d.newPath, "--transition-type", "fade"])
            d.finish()
        }
        function finish() {
            fadeIn.stop(); run.stop(); fadeOut.stop(); loadTimeout.stop(); mapTimeout.stop()
            root.current = d.newPath
            d.phase = "idle"; d.t = 0; d.fade = 0
            d.oldPath = ""; d.newPath = ""; d.mapPath = ""
            const next = d.pending
            d.pending = ""
            if (next) Qt.callLater(() => root.set(next))
        }
    }

    Process {
        id: mapper
        property int gen: -1
        property real pct: -1
        property string stage: ""
        function start(path) {
            gen = d.gen
            pct = -1
            stage = ""
            command = [Quickshell.shellDir + "/scripts/wallfx.py", "map", path]
            running = true
        }
        stdout: StdioCollector { id: mapOut }
        stderr: SplitParser {
            onRead: data => {
                const p = Wall.wallfxProgress(data)
                if (p) { mapper.pct = p.value; mapper.stage = p.label }
            }
        }
        onExited: code => {
            if (d.phase !== "mapping") return
            if (gen !== d.gen) { start(d.newPath); return }
            d.mapPath = code === 0 ? mapOut.text.trim() : ""
            d.load()
        }
    }
    Timer { id: mapTimeout; interval: root.mapTimeoutMs; onTriggered: if (d.phase === "mapping") d.load() }
    Timer { id: loadTimeout; interval: 3000; onTriggered: d.plainSwap() }

    NumberAnimation {
        id: fadeIn; target: d; property: "fade"; from: 0; to: 1
        duration: root.fadeMs; easing.type: Easing.OutQuad
        onFinished: {
            d.phase = "run"
            run.duration = d.outline ? root.outlineMs : root.bloomMs
            run.restart()
        }
    }
    // t is time, so linear: the shader eases each stretch itself.
    NumberAnimation {
        id: run; target: d; property: "t"; from: 0; to: 1; easing.type: Easing.Linear
        onFinished: {
            d.phase = "swap"
            swapper.command = ["awww", "img", d.newPath, "--transition-type", "none"]
            swapper.running = true
            swapTimeout.restart()
        }
    }
    // awww img returns once the daemon has the image (a GIF is decoded first).
    Process {
        id: swapper
        onExited: if (d.phase === "swap") { swapTimeout.stop(); d.phase = "fadeout"; fadeOut.restart() }
    }
    Timer { id: swapTimeout; interval: 15000; onTriggered: if (d.phase === "swap") { d.phase = "fadeout"; fadeOut.restart() } }
    // A short wait first, so awww has surely presented the new image.
    SequentialAnimation {
        id: fadeOut
        PauseAnimation { duration: 100 }
        NumberAnimation { target: d; property: "fade"; to: 0; duration: root.fadeMs }
        ScriptAction { script: d.finish() }
    }

    // What awww shows at startup (the daemon may still be starting).
    Process {
        id: query
        property int tries: 0
        command: ["awww", "query"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.current = Wall.displayed(text) || root.current }
        onExited: code => { if (code !== 0 && ++tries < 10) retry.start() }
    }
    Timer { id: retry; interval: 500; onTriggered: query.running = true }

    // ── The overlay, one per screen ───────────────────────────
    Variants {
        id: overlays
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            visible: d.phase !== "idle" && d.phase !== "mapping"
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "quickshell:wallfx"
            exclusionMode: ExclusionMode.Ignore
            anchors { top: true; bottom: true; left: true; right: true }
            mask: Region {}

            readonly property bool loaded: oldImg.status === Image.Ready && newImg.status === Image.Ready
                                           && (!d.outline || mapImg.status === Image.Ready)
            readonly property bool failed: oldImg.status === Image.Error || newImg.status === Image.Error
                                           || mapImg.status === Image.Error
            onLoadedChanged: d.checkReady()
            onFailedChanged: d.checkReady()

            function crop(img) {
                const c = Wall.coverCrop(img.implicitWidth, img.implicitHeight, width, height)
                return Qt.vector4d(c.x, c.y, c.w, c.h)
            }

            // Decoded at the smallest size that still covers the screens, once
            // for all of them (cache: true), from the moment the change starts.
            Image {
                id: oldImg; visible: false; asynchronous: true
                fillMode: Image.PreserveAspectCrop; sourceSize: d.decodeSize
                source: d.phase !== "idle" && d.oldPath ? "file://" + d.oldPath : ""
            }
            Image {
                id: newImg; visible: false; asynchronous: true
                fillMode: Image.PreserveAspectCrop; sourceSize: d.decodeSize
                source: d.phase !== "idle" && d.newPath ? "file://" + d.newPath : ""
            }
            Image {
                id: mapImg; visible: false; asynchronous: true
                source: d.phase !== "idle" && d.mapPath ? "file://" + d.mapPath : ""
            }

            ShaderEffect {
                anchors.fill: parent
                opacity: d.fade
                visible: win.loaded

                property real t: d.t
                property real mode: d.outline ? 1 : 0
                property real sw: width
                property real sh: height
                property real mw: Math.max(1, mapImg.implicitWidth)
                property real lineW: root.lineWidth
                property real sdRange: 12      // wallfx.py SD_RANGE
                property real seed: d.seed
                property vector4d cropOld: win.crop(oldImg)
                property vector4d cropNew: win.crop(newImg)
                property vector4d ink: Qt.vector4d(root.ink.r, root.ink.g, root.ink.b, 1)
                property var oldTex: oldImg
                property var newTex: newImg
                property var mapTex: d.outline ? mapImg : newImg

                fragmentShader: Qt.resolvedUrl("shaders/wallfx.frag.qsb")
            }
        }
    }
}
