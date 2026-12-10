pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "lib/stats.js" as Stats

// One sampler for the whole shell, however many bars bind to it.
Singleton {
    id: root

    property int pollMs: 1000
    property int diskPollMs: 30000
    property string diskMount: "/"

    // ── Readings ───────────────────────────────────────────────
    readonly property alias cpuPct: d.cpuPct
    readonly property alias memPct: d.memPct
    readonly property alias swapPct: d.swapPct
    readonly property alias hasSwap: d.hasSwap
    readonly property alias iface: d.iface           // default-route interface
    readonly property alias rxRate: d.rxRate         // bytes/s
    readonly property alias txRate: d.txRate         // bytes/s
    readonly property alias diskUsedPct: d.diskUsedPct
    readonly property alias uptimeSeconds: d.uptimeSeconds

    QtObject {
        id: d
        property real cpuPct: 0
        property real memPct: 0
        property real swapPct: 0
        property bool hasSwap: false
        property string iface: ""
        property real rxRate: 0
        property real txRate: 0
        property int diskUsedPct: 0
        property real uptimeSeconds: 0

        property var lastCpu: null
        property var lastRx: null
        property var lastTx: null
        property real lastNetAt: 0
    }

    FileView { id: statFile;   path: "/proc/stat" }
    FileView { id: memFile;    path: "/proc/meminfo" }
    FileView { id: routeFile;  path: "/proc/net/route" }
    FileView { id: uptimeFile; path: "/proc/uptime" }
    FileView { id: rxFile; path: d.iface ? `/sys/class/net/${d.iface}/statistics/rx_bytes` : "" }
    FileView { id: txFile; path: d.iface ? `/sys/class/net/${d.iface}/statistics/tx_bytes` : "" }

    function sample() {
        for (const f of [statFile, memFile, routeFile, uptimeFile, rxFile, txFile])
            if (f.path) f.reload()

        const cpu = Stats.cpuSample(statFile.text())
        const pct = Stats.cpuPercent(d.lastCpu, cpu)
        if (pct !== null) d.cpuPct = pct
        d.lastCpu = cpu

        const mem = Stats.memory(memFile.text())
        d.memPct = mem.memPct
        d.swapPct = mem.swapPct
        d.hasSwap = mem.swapTotalKb > 0

        const up = Stats.uptimeSeconds(uptimeFile.text())
        if (up !== null) d.uptimeSeconds = up

        const iface = Stats.defaultInterface(routeFile.text())
        if (iface !== d.iface) {
            // New interface: its counters start a fresh baseline.
            d.iface = iface
            d.lastRx = d.lastTx = null
            d.rxRate = d.txRate = 0
            return
        }
        if (!iface) return
        const now = Date.now()
        const rx = parseInt(rxFile.text()), tx = parseInt(txFile.text())
        if (isNaN(rx) || isNaN(tx)) return
        const secs = (now - d.lastNetAt) / 1000
        d.rxRate = Stats.rate(d.lastRx, rx, secs)
        d.txRate = Stats.rate(d.lastTx, tx, secs)
        d.lastRx = rx; d.lastTx = tx; d.lastNetAt = now
    }

    Timer {
        interval: root.pollMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    Process {
        id: df
        command: ["df", "-P", "-B1", root.diskMount]
        stdout: StdioCollector {
            onStreamFinished: {
                const pct = Stats.diskUsedPercent(text, root.diskMount)
                if (pct !== null) d.diskUsedPct = pct
            }
        }
    }

    Timer {
        interval: root.diskPollMs
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }
}
