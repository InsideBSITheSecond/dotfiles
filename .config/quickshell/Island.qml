import QtQuick
import QtQuick.Layouts

// A rounded group of bar widgets, sized to its content.
Rectangle {
  id: root
  default property alias content: row.data
  property alias spacing: row.spacing
  property int padding: 10

  implicitWidth: row.implicitWidth + 2 * padding
  implicitHeight: Theme.islandHeight
  radius: Theme.islandRadius
  color: Theme.surface

  RowLayout {
    id: row
    x: root.padding
    anchors.verticalCenter: parent.verticalCenter
    spacing: 12
  }
}
