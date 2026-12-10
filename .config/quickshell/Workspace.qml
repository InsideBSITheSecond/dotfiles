import QtQuick
import Quickshell

// The strip of workspace slots for one screen.
Row {
  id: root
  required property ShellScreen screen
  property color color

  MonitorWorkspaces { id: workspaces; screen: root.screen }

  function glyphFor(s) {
    switch (s.state) {
      case "focused": return ""
      case "shown":   return ""
      case "urgent":  return ""
      default:        return s.label
    }
  }

  Repeater {
    model: workspaces.slots

    Text {
      required property var modelData
      text: root.glyphFor(modelData) + " "
      color: root.color
      opacity: modelData.state === "empty" ? 0.35 : 1
      font.pointSize: 18

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: workspaces.activate(modelData.slot)
      }
    }
  }
}
