import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "lib/media.js" as Media

// Now-playing controls for any MPRIS player (mpd through mpd-mpris, browsers,
// Spotify, ...). The bar shows prev / play-pause / next and the track; click
// the track for a popup with art, a seekable progress bar and a player switch.
// Hidden while no player is running.
RowLayout {
  id: root
  property int maxLabelWidth: 260
  property bool open: false

  // The player that last started playing, or the one picked by hand.
  property string focusId: ""
  readonly property var players: Mpris.players.values
  readonly property MprisPlayer player: Media.pickPlayer(players, focusId)

  visible: player !== null
  spacing: 8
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

  function cyclePlayer(step) {
    const p = Media.nextPlayer(players, player, step)
    if (p) focusId = p.dbusName
  }

  readonly property string title: player ? Media.trackLabel(player.trackTitle, "", player.identity) : ""
  readonly property string artist: player ? (player.trackArtist || "") : ""

  // A glyph that recolours on hover and runs `clicked` when enabled.
  component IconButton: StyledText {
    id: btn
    property bool active: true
    signal clicked()
    color: !active ? Theme.subtext : area.containsMouse ? Theme.accent : Theme.text
    Behavior on color { ColorAnimation { duration: Theme.animMs } }
    MouseArea {
      id: area
      anchors.fill: parent
      anchors.margins: -3
      hoverEnabled: true
      cursorShape: btn.active ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (btn.active) btn.clicked()
    }
  }

  // ── Bar ──────────────────────────────────────────────────────
  RowLayout {
    spacing: 10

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
  }

  StyledText {
    id: label
    Layout.maximumWidth: root.maxLabelWidth
    elide: Text.ElideRight
    text: root.player ? Media.trackLabel(root.player.trackTitle, root.artist, root.player.identity) : ""
    color: labelArea.containsMouse || root.open ? Theme.text : Theme.subtext
    Behavior on color { ColorAnimation { duration: Theme.animMs } }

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

    // Scroll over the track to switch between players.
    WheelHandler {
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      onWheel: ev => {
        const d = ev.angleDelta.y || ev.angleDelta.x
        if (d !== 0) root.cyclePlayer(d > 0 ? -1 : 1)
      }
    }
  }

  // ── Popup ────────────────────────────────────────────────────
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
    implicitHeight: card.implicitHeight

    // Close on a click anywhere outside the popup or the bar.
    HyprlandFocusGrab {
      windows: [popup, root.QsWindow.window]
      active: popup.visible
      onCleared: root.open = false
    }

    // MPRIS doesn't push position updates; ask for them while it's visible.
    Timer {
      interval: 1000
      repeat: true
      running: popup.visible && !!root.player && root.player.isPlaying
      onTriggered: root.player.positionChanged()
    }

    Rectangle {
      id: card
      anchors.fill: parent
      implicitHeight: content.implicitHeight + 24
      radius: Theme.islandRadius
      color: Theme.surface
      border.width: 1
      border.color: Theme.transparentize(Theme.text, 0.9)

      ColumnLayout {
        id: content
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10

        // Player name, with arrows when there's more than one.
        RowLayout {
          Layout.fillWidth: true
          spacing: 8
          IconButton {
            visible: root.players.length > 1
            text: "󰅁"
            font.pixelSize: Theme.fontSizeSmall
            onClicked: root.cyclePlayer(-1)
          }
          StyledText {
            Layout.fillWidth: true
            text: root.player ? root.player.identity : ""
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.subtext
            elide: Text.ElideRight
          }
          IconButton {
            visible: root.players.length > 1
            text: "󰅂"
            font.pixelSize: Theme.fontSizeSmall
            onClicked: root.cyclePlayer(1)
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: 12

          ClippingRectangle {
            Layout.preferredWidth: 84
            Layout.preferredHeight: 84
            radius: 6
            color: Theme.panel

            Image {
              id: art
              anchors.fill: parent
              source: root.player ? root.player.trackArtUrl : ""
              sourceSize: Qt.size(168, 168)
              fillMode: Image.PreserveAspectCrop
              asynchronous: true
            }
            StyledText {
              anchors.centerIn: parent
              visible: art.status !== Image.Ready
              text: "󰝚"
              font.pixelSize: 32
              color: Theme.subtext
            }
          }

          ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            StyledText {
              Layout.fillWidth: true
              text: root.title
              font.weight: Font.DemiBold
              elide: Text.ElideRight
            }
            StyledText {
              Layout.fillWidth: true
              visible: text.length > 0
              text: root.artist
              color: Theme.subtext
              elide: Text.ElideRight
            }
            StyledText {
              Layout.fillWidth: true
              visible: text.length > 0
              text: root.player ? (root.player.trackAlbum || "") : ""
              font.pixelSize: Theme.fontSizeSmall
              color: Theme.subtext
              elide: Text.ElideRight
            }
          }
        }

        // Progress; click or drag to seek when the player allows it.
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 4
          visible: !!root.player && root.player.lengthSupported && Media.hasLength(root.player.length)

          Item {
            Layout.fillWidth: true
            implicitHeight: 12

            Rectangle {
              id: track
              anchors.verticalCenter: parent.verticalCenter
              width: parent.width
              height: seekArea.containsMouse ? 6 : 4
              radius: height / 2
              color: Theme.transparentize(Theme.text, 0.85)
              Behavior on height { NumberAnimation { duration: Theme.animMs } }

              Rectangle {
                width: track.width * (root.player ? Media.progress(root.player.position, root.player.length) : 0)
                height: parent.height
                radius: parent.radius
                color: Theme.accent
              }
            }

            MouseArea {
              id: seekArea
              anchors.fill: parent
              hoverEnabled: true
              enabled: !!root.player && root.player.canSeek && root.player.positionSupported
              cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
              function seekTo(x) {
                root.player.position = Math.max(0, Math.min(1, x / width)) * root.player.length
              }
              onPressed: ev => seekTo(ev.x)
              onPositionChanged: ev => { if (pressed) seekTo(ev.x) }
            }
          }

          RowLayout {
            Layout.fillWidth: true
            StyledText {
              text: root.player ? Media.formatTime(root.player.position) : ""
              font.pixelSize: Theme.fontSizeSmall
              color: Theme.subtext
            }
            Item { Layout.fillWidth: true }
            StyledText {
              text: root.player ? Media.formatTime(root.player.length) : ""
              font.pixelSize: Theme.fontSizeSmall
              color: Theme.subtext
            }
          }
        }

        RowLayout {
          Layout.alignment: Qt.AlignHCenter
          spacing: 22

          IconButton {
            text: "󰒝"
            visible: !!root.player && root.player.shuffleSupported
            color: root.player && root.player.shuffle ? Theme.accent : Theme.subtext
            onClicked: root.player.shuffle = !root.player.shuffle
          }
          IconButton {
            text: "󰒮"
            font.pixelSize: 18
            active: !!root.player && root.player.canGoPrevious
            onClicked: root.player.previous()
          }
          IconButton {
            text: root.player && root.player.isPlaying ? "󰏤" : "󰐊"
            font.pixelSize: 24
            active: !!root.player && root.player.canTogglePlaying
            onClicked: root.player.togglePlaying()
          }
          IconButton {
            text: "󰒭"
            font.pixelSize: 18
            active: !!root.player && root.player.canGoNext
            onClicked: root.player.next()
          }
          IconButton {
            readonly property var loop: root.player ? root.player.loopState : MprisLoopState.None
            text: loop === MprisLoopState.Track ? "󰑘" : "󰑖"
            visible: !!root.player && root.player.loopSupported
            color: loop === MprisLoopState.None ? Theme.subtext : Theme.accent
            onClicked: root.player.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist
                                             : loop === MprisLoopState.Playlist ? MprisLoopState.Track
                                             : MprisLoopState.None
          }
        }
      }
    }
  }
}
