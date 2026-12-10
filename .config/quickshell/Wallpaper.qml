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
// Keys: SUPER+W opens the picker, SUPER+SHIFT+W picks at random.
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
        command: ["nice", "-n", "19", Quickshell.shellDir + "/scripts/wallfx.py", "warm"].concat(root.folders)
    }

    LazyLoader {
        active: root.pickerOpen
        WallpaperPicker {
            paths: root.paths
            folders: root.folders
            current: root.current
            screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name)
                    ?? Quickshell.screens[0]
            onChosen: path => { root.pickerOpen = false; root.set(path) }
            onDismissed: root.pickerOpen = false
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
        function start(path) {
            gen = d.gen
            command = [Quickshell.shellDir + "/scripts/wallfx.py", "map", path]
            running = true
        }
        stdout: StdioCollector { id: mapOut }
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
