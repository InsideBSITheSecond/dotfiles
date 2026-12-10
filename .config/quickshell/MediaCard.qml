import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "lib/media.js" as Media

// One player in MediaWidget's popup: name, art, track, a seekable progress
// bar and shuffle / prev / play-pause / next / loop.
ColumnLayout {
  id: card
  required property MprisPlayer player
  // Whether the popup is showing; position is only polled while it is.
  property bool live: false

  readonly property string title: player ? Media.trackLabel(player.trackTitle, "", player.identity) : ""
  readonly property string artist: player ? (player.trackArtist || "") : ""

  spacing: 10

  // MPRIS doesn't push position updates; ask for them while visible.
  Timer {
    interval: 1000
    repeat: true
    running: card.live && !!card.player && card.player.isPlaying
    onTriggered: card.player.positionChanged()
  }

  StyledText {
    Layout.fillWidth: true
    text: card.player ? card.player.identity : ""
    font.pixelSize: Theme.fontSizeSmall
    color: Theme.subtext
    elide: Text.ElideRight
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
        source: card.player ? card.player.trackArtUrl : ""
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
        text: card.title
        font.weight: Font.DemiBold
        elide: Text.ElideRight
      }
      StyledText {
        Layout.fillWidth: true
        visible: text.length > 0
        text: card.artist
        color: Theme.subtext
        elide: Text.ElideRight
      }
      StyledText {
        Layout.fillWidth: true
        visible: text.length > 0
        text: card.player ? (card.player.trackAlbum || "") : ""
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
    visible: !!card.player && card.player.lengthSupported && Media.hasLength(card.player.length)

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
          width: track.width * (card.player ? Media.progress(card.player.position, card.player.length) : 0)
          height: parent.height
          radius: parent.radius
          color: Theme.accent
        }
      }

      MouseArea {
        id: seekArea
        anchors.fill: parent
        hoverEnabled: true
        enabled: !!card.player && card.player.canSeek && card.player.positionSupported
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        function seekTo(x) {
          card.player.position = Math.max(0, Math.min(1, x / width)) * card.player.length
        }
        onPressed: ev => seekTo(ev.x)
        onPositionChanged: ev => { if (pressed) seekTo(ev.x) }
      }
    }

    RowLayout {
      Layout.fillWidth: true
      StyledText {
        text: card.player ? Media.formatTime(card.player.position) : ""
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.subtext
      }
      Item { Layout.fillWidth: true }
      StyledText {
        text: card.player ? Media.formatTime(card.player.length) : ""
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
      visible: !!card.player && card.player.shuffleSupported
      color: card.player && card.player.shuffle ? Theme.accent : Theme.subtext
      onClicked: card.player.shuffle = !card.player.shuffle
    }
    IconButton {
      text: "󰒮"
      font.pixelSize: 18
      active: !!card.player && card.player.canGoPrevious
      onClicked: card.player.previous()
    }
    IconButton {
      text: card.player && card.player.isPlaying ? "󰏤" : "󰐊"
      font.pixelSize: 24
      active: !!card.player && card.player.canTogglePlaying
      onClicked: card.player.togglePlaying()
    }
    IconButton {
      text: "󰒭"
      font.pixelSize: 18
      active: !!card.player && card.player.canGoNext
      onClicked: card.player.next()
    }
    IconButton {
      readonly property var loop: card.player ? card.player.loopState : MprisLoopState.None
      text: loop === MprisLoopState.Track ? "󰑘" : "󰑖"
      visible: !!card.player && card.player.loopSupported
      color: loop === MprisLoopState.None ? Theme.subtext : Theme.accent
      onClicked: card.player.loopState = loop === MprisLoopState.None ? MprisLoopState.Playlist
                                       : loop === MprisLoopState.Playlist ? MprisLoopState.Track
                                       : MprisLoopState.None
    }
  }
}
