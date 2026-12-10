import QtQuick
import Quickshell
import "lib/stats.js" as Stats

// Resource readout along the bottom of a screen. All numbers come from
// the shared SystemStats sampler; values are fixed-width so nothing
// shifts as they change.
PanelWindow {
  id: bar
  anchors.bottom: true
  anchors.left: true
  anchors.right: true
  implicitHeight: 22
  color: Theme.transparentize(Theme.surface, 0.45)

  function pct(v) { return Stats.padded(`${v.toFixed(0)}%`, 4) }

  readonly property var readings: [
    { icon: "", value: pct(SystemStats.cpuPct) },                          // cpu
    { icon: "", value: pct(SystemStats.memPct) },                          // memory
    { icon: "", value: SystemStats.hasSwap ? pct(SystemStats.swapPct) : "—   " }, // swap
    { icon: "", value: Stats.padded(Stats.formatRate(SystemStats.txRate), 10) },   // upload
    { icon: "", value: Stats.padded(Stats.formatRate(SystemStats.rxRate), 10) },   // download
    { icon: "", value: pct(SystemStats.diskUsedPct) },                     // disk /
  ]

  Row {
    anchors.left: parent.left
    anchors.leftMargin: 12
    anchors.verticalCenter: parent.verticalCenter
    spacing: 14

    Repeater {
      model: bar.readings.length

      Row {
        required property int index
        spacing: 6

        StyledText {
          text: bar.readings[index].icon
          font.pixelSize: Theme.fontSizeSmall
          color: Theme.subtext
        }
        StyledText {
          text: bar.readings[index].value
          font.pixelSize: Theme.fontSizeSmall
        }
      }
    }
  }
}
