import QtQuick
import Quickshell

// The strip of workspace slots for one screen: the focused slot is an
// accent pill, the slot shown on another monitor a faint one, empty
// slots are dimmed.
Row {
  id: root
  required property ShellScreen screen
  spacing: 2

  MonitorWorkspaces { id: workspaces; screen: root.screen }

  Repeater {
    // A fixed count keeps delegates alive, so state changes animate.
    model: 10

    Rectangle {
      id: pill
      required property int index
      readonly property var slot: workspaces.slots[index] ?? { label: "", state: "empty", slot: index + 1 }
      readonly property bool focused: slot.state === "focused"

      width: focused ? 38 : 26
      height: 22
      radius: height / 2
      color: focused ? Theme.accent
           : slot.state === "shown" ? Theme.transparentize(Theme.accent, 0.75)
           : hover.containsMouse ? Theme.transparentize(Theme.text, 0.9)
           : "transparent"

      Behavior on width { NumberAnimation { duration: Theme.animMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.animCurve } }
      Behavior on color { ColorAnimation { duration: Theme.animMs } }

      StyledText {
        anchors.centerIn: parent
        text: pill.slot.label
        font.pixelSize: Theme.fontSize + 2
        font.bold: pill.focused
        color: pill.focused ? Theme.onAccent
             : pill.slot.state === "urgent" ? Theme.urgent
             : pill.slot.state === "empty" ? Theme.transparentize(Theme.subtext, 0.5)
             : Theme.text
        Behavior on color { ColorAnimation { duration: Theme.animMs } }
      }

      MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: workspaces.activate(pill.slot.slot)
      }
    }
  }
}
