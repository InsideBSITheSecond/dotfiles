import QtQuick
import Quickshell
import Quickshell.Wayland

// A strip of thumbnails along the bottom of one screen.
// ←/→ (or h/l) move, Enter applies, r picks at random, Esc closes.
PanelWindow {
    id: root

    property var paths: []            // wallpaper paths, in display order
    property list<string> folders: [] // where they come from (for the empty message)
    property string current: ""
    signal chosen(string path)
    signal dismissed()

    readonly property int thumbW: 256
    readonly property int thumbH: 144

    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell:wallpaper-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore
    anchors { bottom: true; left: true; right: true }
    margins.bottom: 24
    implicitHeight: panel.height

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 48, Math.max(360, list.contentWidth + 2 * list.anchors.margins))
        height: root.thumbH + 2 * 14 + label.height + 8
        radius: Theme.islandRadius
        color: Theme.transparentize(Theme.panel, 0.08)
        border.color: Theme.transparentize(Theme.text, 0.85)

        ListView {
            id: list
            anchors { fill: parent; margins: 14; bottomMargin: 14 + label.height + 8 }
            orientation: ListView.Horizontal
            spacing: 10
            clip: true
            focus: true
            model: root.paths
            highlightMoveDuration: Theme.animMs
            preferredHighlightBegin: width / 2 - root.thumbW / 2
            preferredHighlightEnd: width / 2 + root.thumbW / 2
            highlightRangeMode: ListView.ApplyRange
            // The list may arrive after the window (the folders are rescanned).
            function showCurrent() {
                const i = root.paths.indexOf(root.current)
                if (i >= 0) { currentIndex = i; positionViewAtIndex(i, ListView.Center) }
            }
            Component.onCompleted: showCurrent()
            onCountChanged: showCurrent()

            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) root.dismissed()
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) apply(currentIndex)
                else if (e.key === Qt.Key_L) incrementCurrentIndex()
                else if (e.key === Qt.Key_H) decrementCurrentIndex()
                else if (e.key === Qt.Key_R && count > 0) apply(Math.floor(Math.random() * count))
                else return
                e.accepted = true
            }
            function apply(i) { if (i >= 0 && i < count) root.chosen(root.paths[i]) }

            delegate: Item {
                id: cell
                required property int index
                required property string modelData
                readonly property string filePath: modelData
                readonly property string fileName: modelData.slice(modelData.lastIndexOf("/") + 1)
                readonly property bool selected: ListView.isCurrentItem
                width: root.thumbW
                height: root.thumbH

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: cell.selected ? 0 : 6
                    radius: Theme.islandRadius
                    color: Theme.surface
                    clip: true
                    Behavior on anchors.margins { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }

                    Image {
                        anchors.fill: parent
                        source: "file://" + cell.filePath
                        sourceSize: Qt.size(root.thumbW * 2, root.thumbH * 2)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        opacity: status === Image.Ready ? (cell.selected ? 1 : 0.6) : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
                    }
                    // The wallpaper on screen now.
                    Rectangle {
                        visible: cell.filePath === root.current
                        anchors { top: parent.top; right: parent.right; margins: 8 }
                        width: 8; height: 8; radius: 4
                        color: Theme.accent
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "transparent"
                        border.width: cell.selected ? 2 : 0
                        border.color: Theme.accent
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: list.currentIndex = cell.index
                    onClicked: list.apply(cell.index)
                }
            }
        }

        Text {
            id: label
            anchors { bottom: parent.bottom; bottomMargin: 10; horizontalCenter: parent.horizontalCenter }
            text: list.count === 0
                  ? "No images in " + root.folders.join(" or ")
                  : (list.currentItem ? list.currentItem.fileName : "")
            color: Theme.subtext
            font.family: Theme.font
            font.pixelSize: Theme.fontSizeSmall
            elide: Text.ElideMiddle
            width: Math.min(implicitWidth, panel.width - 28)
        }
    }
}
