import QtQuick
import Quickshell
import "lib/stats.js" as Stats

// Resource readout along the bottom of a screen. All numbers come from
// the shared SystemStats sampler.
PanelWindow {
  id: bar
  anchors.bottom: true
  anchors.left: true
  anchors.right: true
  implicitHeight: 22
  color: Theme.transparentize(Theme.surface, 0.45)

  readonly property var readings: [
    `CPU ${SystemStats.cpuPct.toFixed(0)}%`,
    `Mem ${SystemStats.memPct.toFixed(0)}%`,
    SystemStats.hasSwap ? `Swap ${SystemStats.swapPct.toFixed(0)}%` : "Swap —",
    SystemStats.iface
      ? `Net ${Stats.formatRate(SystemStats.txRate)}↑ ${Stats.formatRate(SystemStats.rxRate)}↓`
      : "Net —",
    `Disk /: ${SystemStats.diskUsedPct}%`,
  ]

  Row {
    anchors.fill: parent
    anchors.margins: 8
    spacing: 45

    Repeater {
      model: bar.readings.length
      Text {
        required property int index
        text: bar.readings[index]
        font.pixelSize: Theme.fontSizeSmall
        font.family: Theme.font
        color: Theme.text
      }
    }
  }
}
