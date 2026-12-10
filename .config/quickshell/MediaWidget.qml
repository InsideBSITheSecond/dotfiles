import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import "lib/media.js" as Media

// Now-playing for MPRIS players (mpd through mpd-mpris, browsers, ...).
// The bar shows one player, the last to start playing, with prev /
// play-pause / next, its track and "+N" for the others. Click the track
// for a popup with a card for every player. Hidden while none are running.
RowLayout {
  id: root
  property int maxLabelWidth: 260
  property bool open: false

  // The player that last started playing.
  property string focusId: ""
  readonly property var players: Mpris.players.values
  readonly property MprisPlayer player: Media.pickPlayer(players, focusId)

  visible: player !== null
  spacing: 10
  onPlayerChanged: if (!player) open = false

  Instantiator {
    model: Mpris.players
    delegate: Connections {
      required property MprisPlayer modelData
      target: modelData
      function onIsPlayingChanged() {
        if (modelData.isPlaying) root.focusId = modelData.dbusName
      }
    }
  }

  // ── Bar ──────────────────────────────────────────────────────
  IconButton {
    text: "󰒮"
    active: !!root.player && root.player.canGoPrevious
    onClicked: root.player.previous()
  }
  IconButton {
    text: root.player && root.player.isPlaying ? "󰏤" : "󰐊"
    active: !!root.player && root.player.canTogglePlaying
    onClicked: root.player.togglePlaying()
  }
  IconButton {
    text: "󰒭"
    active: !!root.player && root.player.canGoNext
    onClicked: root.player.next()
  }

  Item {
    id: label
    implicitWidth: labelRow.implicitWidth
    implicitHeight: labelRow.implicitHeight

    RowLayout {
      id: labelRow
      anchors.fill: parent
      spacing: 6

      StyledText {
        Layout.maximumWidth: root.maxLabelWidth
        elide: Text.ElideRight
        text: root.player ? Media.trackLabel(root.player.trackTitle, root.player.trackArtist, root.player.identity) : ""
        color: labelArea.containsMouse || root.open ? Theme.text : Theme.subtext
        Behavior on color { ColorAnimation { duration: Theme.animMs } }
      }
      StyledText {
        visible: root.players.length > 1
        text: `+${root.players.length - 1}`
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.accent
      }
    }

    MouseArea {
      id: labelArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton | Qt.MiddleButton
      onClicked: ev => {
        if (ev.button === Qt.MiddleButton) root.player.togglePlaying()
        else root.open = !root.open
      }
    }
  }

  // ── Popup: one card per player ───────────────────────────────
  PopupWindow {
    id: popup
    anchor.item: label
    anchor.rect.y: Math.round(label.height) + 9
    anchor.rect.width: Math.round(label.width)
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    visible: root.open && !!root.player
    color: "transparent"
    implicitWidth: 360
    implicitHeight: frame.implicitHeight

    // Close on a click anywhere outside the popup or the bar.
    HyprlandFocusGrab {
      windows: [popup, root.QsWindow.window]
      active: popup.visible
      onCleared: root.open = false
    }

    Rectangle {
      id: frame
      anchors.fill: parent
      implicitHeight: cards.implicitHeight + 24
      radius: Theme.islandRadius
      color: Theme.surface
      border.width: 1
      border.color: Theme.transparentize(Theme.text, 0.9)

      ColumnLayout {
        id: cards
        anchors.fill: parent
        anchors.margins: 12
        spacing: 14

        Repeater {
          model: Mpris.players

          ColumnLayout {
            id: entry
            required property MprisPlayer modelData
            required property int index
            Layout.fillWidth: true
            spacing: 14

            Rectangle {
              visible: entry.index > 0
              Layout.fillWidth: true
              Layout.preferredHeight: 1
              color: Theme.transparentize(Theme.text, 0.88)
            }
            MediaCard {
              Layout.fillWidth: true
              player: entry.modelData
              live: popup.visible
            }
          }
        }
      }
    }
  }
}
