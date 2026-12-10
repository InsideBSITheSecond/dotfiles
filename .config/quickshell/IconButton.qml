import QtQuick

// A glyph that recolours on hover and emits `clicked` while `active`.
StyledText {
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
