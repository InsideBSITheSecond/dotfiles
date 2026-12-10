import QtQuick
import Quickshell
import Quickshell.Wayland

StyledText {
  id: windowName

  property var screen

  // cache the last seen active title for THIS screen
  property string lastTitleOnThisScreen: ""

  function maybeUpdateFromActive() {
    const tl = ToplevelManager.activeToplevel
    if (!tl) return
    // If the active toplevel is on this PanelWindow's screen, record its title
    if (tl.screens.indexOf(windowName.screen) !== -1) {
      lastTitleOnThisScreen = tl.title || ""
    }
  }

  // update when the active window changes
  Connections {
    target: ToplevelManager
    function onActiveToplevelChanged() { windowName.maybeUpdateFromActive() }
  }

  // also update when the active window’s title changes (e.g., browser tab change)
  Connections {
    target: ToplevelManager.activeToplevel
    ignoreUnknownSignals: true
    function onTitleChanged() { windowName.maybeUpdateFromActive() }
  }

  // initial fill
  Component.onCompleted: maybeUpdateFromActive()
  text: lastTitleOnThisScreen.length ? lastTitleOnThisScreen : "—"
}