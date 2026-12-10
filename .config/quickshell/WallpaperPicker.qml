import QtQuick
import Quickshell
import Quickshell.Wayland

// A strip of slanted cards along the bottom of one screen; the selected one
// opens out wide. Two sources: the local folders, and wallhaven.cc.
//   ←/→ (h/l) move   Enter applies   r random   Tab local ↔ online   Esc closes
//   mouse: click a card to open it, click the open card to apply
//   online only:  / search   s save to the wallpaper folder
// Online picks are only downloaded to a cache; `s` is what keeps one.
PanelWindow {
    id: root

    // [{ path, thumb, name, detail, url }]: path is where the file is (or
    // will be, once downloaded); url is set for online entries.
    property var entries: []
    property list<string> folders: [] // for the empty message
    property string current: ""
    property bool online: false
    property string query: ""
    property string status: ""
    signal chosen(var entry)
    signal saveWanted(var entry)
    signal sourceToggled()
    signal searched(string query)
    signal moreWanted()
    signal dismissed()

    readonly property int cardH: 190
    readonly property int cardW: 120        // folded
    readonly property int openW: 340        // selected
    readonly property real slant: 0.28      // horizontal shift per pixel of height
    readonly property real lean: slant * cardH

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
        width: Math.min(parent.width - 48, 1400)
        height: header.height + root.cardH + 3 * 14
        radius: Theme.islandRadius
        color: Theme.transparentize(Theme.panel, 0.08)
        border.color: Theme.transparentize(Theme.text, 0.85)

        // ── Header: source tabs, search, status ───────────────
        Item {
            id: header
            anchors { top: parent.top; left: parent.left; right: parent.right; margins: 14 }
            height: 24

            Row {
                id: tabs
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: ["Local", "Online"]
                    Rectangle {
                        required property string modelData
                        required property int index
                        readonly property bool on: (index === 1) === root.online
                        width: tabText.implicitWidth + 20; height: 22
                        radius: height / 2
                        color: on ? Theme.accent : Theme.transparentize(Theme.surface, 0.3)
                        Behavior on color { ColorAnimation { duration: Theme.animMs } }
                        Text {
                            id: tabText
                            anchors.centerIn: parent
                            text: parent.modelData
                            color: parent.on ? Theme.onAccent : Theme.subtext
                            font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: if (!parent.on) root.sourceToggled()
                        }
                    }
                }
            }

            // Search box (online only).
            Rectangle {
                id: searchBox
                visible: root.online
                anchors { left: tabs.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                width: 280; height: 22
                radius: height / 2
                color: Theme.transparentize(Theme.surface, 0.3)
                border.width: search.activeFocus ? 1 : 0
                border.color: Theme.accent
                TextInput {
                    id: search
                    anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    text: root.query
                    color: Theme.text
                    font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
                            root.searched(text); list.forceActiveFocus()
                        } else if (e.key === Qt.Key_Escape || e.key === Qt.Key_Tab) {
                            text = root.query; list.forceActiveFocus()
                        } else return
                        e.accepted = true
                    }
                }
                Text {
                    visible: !search.text && !search.activeFocus
                    anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                    text: "/  search wallhaven (empty: top list)"
                    color: Theme.subtext
                    font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: search.forceActiveFocus() }
            }

            Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Math.min(implicitWidth, parent.width - (root.online ? searchBox.x + searchBox.width : tabs.width) - 24)
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: root.status || (list.count === 0 ? (root.online ? "" : "No images in " + root.folders.join(" or "))
                      : root.online ? "Enter apply · s save · / search · Tab local"
                      : "Enter apply · r random · Tab online")
                color: Theme.subtext
                font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
            }
        }

        // ── The cards ─────────────────────────────────────────
        ListView {
            id: list
            anchors { top: header.bottom; topMargin: 14; left: parent.left; right: parent.right
                      leftMargin: 14 + root.lean / 2; rightMargin: 14 + root.lean / 2 }
            height: root.cardH
            orientation: ListView.Horizontal
            spacing: 10
            focus: true
            model: root.entries
            highlightMoveDuration: Theme.animMs * 2
            preferredHighlightBegin: width / 2 - root.openW / 2
            preferredHighlightEnd: width / 2 + root.openW / 2
            highlightRangeMode: ListView.ApplyRange
            // The list may arrive after the window (folders rescanned, pages fetched).
            property bool placed: false
            function showCurrent() {
                if (placed) return
                const i = root.entries.findIndex(e => e.path === root.current)
                if (i >= 0) { currentIndex = i; positionViewAtIndex(i, ListView.Center); placed = true }
            }
            Component.onCompleted: showCurrent()
            onCountChanged: { if (count === 0) placed = false; showCurrent() }
            // Fetch the next page before the end comes into view.
            onCurrentIndexChanged: if (root.online && count > 0 && currentIndex >= count - 6) root.moreWanted()

            Keys.onPressed: e => {
                if (e.key === Qt.Key_Escape) root.dismissed()
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) apply(currentIndex)
                else if (e.key === Qt.Key_L) incrementCurrentIndex()
                else if (e.key === Qt.Key_H) decrementCurrentIndex()
                else if (e.key === Qt.Key_R && count > 0) apply(Math.floor(Math.random() * count))
                else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) { placed = false; root.sourceToggled() }
                else if (e.key === Qt.Key_Slash && root.online) search.forceActiveFocus()
                else if (e.key === Qt.Key_S && root.online && currentIndex >= 0) root.saveWanted(root.entries[currentIndex])
                else return
                e.accepted = true
            }
            function apply(i) { if (i >= 0 && i < count) root.chosen(root.entries[i]) }

            delegate: Item {
                id: cell
                required property int index
                required property var modelData
                readonly property bool selected: ListView.isCurrentItem
                width: selected ? root.openW : root.cardW
                height: root.cardH
                z: selected ? 1 : 0
                Behavior on width { NumberAnimation { duration: Theme.animMs * 1.5; easing.type: Easing.OutCubic } }

                // The card: sheared, so its sides run on the diagonal. Clipping
                // follows the shear, and so does the mouse.
                Item {
                    id: card
                    anchors.fill: parent
                    anchors.topMargin: cell.selected ? 0 : 10
                    anchors.bottomMargin: cell.selected ? 0 : 10
                    Behavior on anchors.topMargin { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
                    Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
                    clip: true
                    // x' = x - slant * (y - h/2): leans right, centred on the middle line.
                    transform: Matrix4x4 {
                        matrix: Qt.matrix4x4(1, -root.slant, 0, root.slant * card.height / 2,
                                             0, 1, 0, 0,  0, 0, 1, 0,  0, 0, 0, 1)
                    }

                    Rectangle { anchors.fill: parent; color: Theme.surface }

                    // Un-sheared again, and wide enough to fill the slanted card.
                    Item {
                        x: -root.slant * card.height / 2
                        width: card.width + root.slant * card.height
                        height: card.height
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(1, root.slant, 0, -root.slant * card.height / 2,
                                                 0, 1, 0, 0,  0, 0, 1, 0,  0, 0, 0, 1)
                        }
                        Image {
                            id: img
                            anchors.fill: parent
                            source: cell.modelData.thumb
                            sourceSize: Qt.size(root.openW * 2, root.cardH * 2)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            opacity: status === Image.Ready ? (cell.selected ? 1 : 0.55) : 0
                            scale: cell.selected ? 1.0 : 1.08
                            Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
                            Behavior on scale { NumberAnimation { duration: Theme.animMs * 1.5; easing.type: Easing.OutCubic } }
                        }
                        Text {
                            visible: img.status !== Image.Ready
                            anchors.centerIn: parent
                            text: img.status === Image.Error ? "✕" : "…"
                            color: Theme.subtext
                            font.family: Theme.font; font.pixelSize: Theme.fontSize
                        }
                        // Caption on the open card.
                        Rectangle {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                            height: 44
                            opacity: cell.selected ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
                            gradient: Gradient {
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.7) }
                            }
                            Text {
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                                          leftMargin: root.lean / 2 + 4; rightMargin: root.lean / 2 + 4; bottomMargin: 8 }
                                text: cell.modelData.name + (cell.modelData.detail ? "  ·  " + cell.modelData.detail : "")
                                color: "white"
                                elide: Text.ElideMiddle
                                font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                            }
                        }
                    }

                    // The wallpaper on screen now.
                    Rectangle {
                        visible: cell.modelData.path === root.current
                        anchors { top: parent.top; right: parent.right; topMargin: 10; rightMargin: 14 }
                        width: 8; height: 8; radius: 4
                        color: Theme.accent
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.width: cell.selected ? 2 : 1
                        border.color: cell.selected ? Theme.accent : Theme.transparentize(Theme.text, 0.85)
                    }
                    // Not on hover: the open card would shift the strip under
                    // the pointer. Click to open, click the open one to apply.
                    MouseArea {
                        anchors.fill: parent
                        onClicked: cell.selected ? list.apply(cell.index) : (list.currentIndex = cell.index)
                    }
                }
            }
        }
    }
}
