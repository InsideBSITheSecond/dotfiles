import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris

// Now-playing controls for every running MPRIS player (mpd through
// mpd-mpris, browsers, Spotify, ...), side by side in the order the players
// appeared, split by a thin rule. Takes no space while nothing is running.
RowLayout {
  id: root
  // Track labels narrow a little once several players share the bar.
  property int maxLabelWidth: players.count > 1 ? 200 : 260

  visible: players.count > 0
  spacing: 12

  Repeater {
    id: players
    model: Mpris.players

    RowLayout {
      id: entry
      required property MprisPlayer modelData
      required property int index
      spacing: 12

      Rectangle {
        visible: entry.index > 0
        Layout.preferredWidth: 1
        Layout.preferredHeight: Theme.islandHeight - 12
        color: Theme.transparentize(Theme.text, 0.8)
      }

      MediaPlayer {
        player: entry.modelData
        maxLabelWidth: root.maxLabelWidth
      }
    }
  }
}
