import QtQuick
import Quickshell
import "lib/stats.js" as Stats

// "user (hh:mm:ss uptime)"
Text {
  readonly property string loginName: Quickshell.env("USER")
  text: `${loginName} (${Stats.formatUptime(SystemStats.uptimeSeconds)})`
}
