pragma Singleton

import Quickshell
import QtQuick

Singleton {
  id: root
  // an expression can be broken across multiple lines using {}
  readonly property string time: {
    return Qt.formatDateTime(clock.date, "ddd d MMM  HH:mm")
  }

  SystemClock {
    id: clock
    precision: SystemClock.Minutes
  }
}