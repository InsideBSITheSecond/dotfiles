import QtQuick
import Quickshell
import "lib/stats.js" as Stats

// "user · up 4h 09m"
StyledText {
  readonly property string loginName: Quickshell.env("USER")
  text: `${loginName} · up ${Stats.formatUptime(SystemStats.uptimeSeconds)}`
}
