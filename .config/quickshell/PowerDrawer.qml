// PowerDrawer.qml
import QtQuick 2.15
import QtQuick.Layouts 1.15

Item {
  id: root
  // ---- config ----
  property int pad: 0
  property int gap: 10
  property int animMs: 300
  property int iconPx: 15
  property string leaderGlyph: "󰤁"
  // Shown right-to-left next to the leader: [{ glyph, trigger }]
  property var actions: [
    { glyph: "\uf011", trigger: Session.shutdown },          // nf-fa-power_off
    { glyph: "\uf303", trigger: Session.reboot },            // nf-linux-archlinux
    { glyph: "\uf17a", trigger: Session.rebootIntoWindows }, // nf-fa-windows
    { glyph: "\udb81\uddfc", trigger: Session.logout },      // nf-md-logout
  ]

  // ---- internal state ----
  property bool expanded: false

  // ---- size math ----
  readonly property int leaderW: leader.implicitWidth
  readonly property int extraW: extraRow.implicitWidth
  readonly property int collapsedW: leaderW + pad*2
  readonly property int fullW: leaderW + (extraW > 0 ? gap + extraW : 0) + pad*2

  // The drawer itself grows, so whatever holds it (the bar island)
  // widens with it instead of reserving the expanded width up front.
  implicitWidth: expanded ? fullW : collapsedW
  implicitHeight: Math.max(leader.implicitHeight, extraRow.implicitHeight) + pad*2
  Behavior on implicitWidth { NumberAnimation { duration: animMs; easing.type: Easing.InOutCubic } }
  clip: true

  // One hover tracker layered on top; doesn’t steal clicks
  MouseArea {
    id: hoverArea
    anchors.fill: parent
    z: 9999
    hoverEnabled: true
    acceptedButtons: Qt.NoButton
    onEntered: {
      collapseTimer.stop()
      root.expanded = true
    }
    onExited: collapseTimer.restart()
  }

  Timer {
    id: collapseTimer
    interval: 200
    onTriggered: if (!hoverArea.containsMouse) root.expanded = false
  }

  // Content keeps its full width, pinned to the right edge, so the
  // leader stays put while the actions are revealed to its left.
  Item {
    id: slider
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: root.fullW

    Row {
      id: row
      anchors.fill: parent
      anchors.margins: pad
      spacing: gap
      // right-align the content so the leader hugs the right edge
      layoutDirection: Qt.RightToLeft

      // --- Leader (always at the right edge) ---
      Item {
        id: leader
        implicitWidth: leaderText.implicitWidth + 4
        implicitHeight: leaderText.implicitHeight

        Text {
          id: leaderText
          anchors.centerIn: parent
          text: leaderGlyph
          font.pixelSize: iconPx
          font.family: Theme.font
          color: Theme.text
        }

        // Click only; no hover here to avoid hover fights
        MouseArea {
          anchors.fill: parent
          onClicked: {
            // default action (optional)
          }
        }
      }

      // --- Extra icons (fade in/out; never toggling visible hard) ---
      Row {
        id: extraRow
        spacing: gap
        opacity: root.expanded ? 1 : 0
        // keep visible = true so nothing disappears during animation
        // (clipping + opacity handle the effect)
        Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

        Repeater {
          model: root.actions
          delegate: Item {
            required property var modelData
            implicitWidth: glyph.implicitWidth + 4
            implicitHeight: glyph.implicitHeight

            Text {
              id: glyph
              anchors.centerIn: parent
              text: modelData.glyph
              font.pixelSize: iconPx
              font.family: Theme.font
              color: action.containsMouse ? Theme.accent : Theme.text
              Behavior on color { ColorAnimation { duration: Theme.animMs } }
            }
            MouseArea {
              id: action
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: modelData.trigger()
            }
          }
        }
      }
    }
  }
}