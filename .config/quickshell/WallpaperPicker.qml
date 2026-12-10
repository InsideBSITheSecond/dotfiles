import QtQuick
import Quickshell
import Quickshell.Wayland
import "lib/wallpaper.js" as Wall

// A strip of slanted cards along the bottom of one screen; the selected one
// opens out wide. Sources: the local folders, and a few wallpaper sites.
//   ←/→ (h/l) move   Enter applies   r random   Esc closes
//   Tab / Shift+Tab next / previous source   ↑ big preview with tags, ↓ back
//   mouse: click a card to open it, click the open card to apply
//   online only:  / search   s save to the wallpaper folder   f screen-shape filter
// Online picks are only downloaded to a cache; `s` is what keeps one.
PanelWindow {
    id: root

    // [{ path, thumb, name, detail, url }]: path is where the file is (or
    // will be, once downloaded); url is set for online entries.
    property var entries: []
    property list<string> folders: [] // for the empty message
    property string current: ""
    property var sources: []          // [{ id, name, search }], "local" first
    property string sourceId: "local"
    readonly property bool online: sourceId !== "local"
    property bool searchable: false
    property bool fitScreen: true
    property string ratioLabel: ""
    property string query: ""
    property string status: ""
    property var task: null           // { label, value } while something runs
    property var tagCache: ({})       // wallhaven tags by entry id
    property bool previewing: false   // ↑: the big preview above the strip
    readonly property var selected: list.currentIndex >= 0 ? root.entries[list.currentIndex] ?? null : null
    readonly property var selectedTags: !selected ? []
        : selected.meta && selected.meta.tags && selected.meta.tags.length ? selected.meta.tags
        : tagCache[selected.id] ?? []
    signal detailsWanted(var entry)
    signal chosen(var entry)
    signal saveWanted(var entry)
    signal sourceWanted(string id)
    signal sourceCycled(int step)
    signal fitToggled()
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
        width: Math.min(parent.width - 48, root.previewing ? 2400 : 1400)
        readonly property int stripH: header.height + root.cardH + 3 * 14
        readonly property int screenH: root.screen ? root.screen.height : 1080
        height: root.previewing ? Math.max(stripH, screenH - 48 - 24) : stripH
        Behavior on height { NumberAnimation { duration: Theme.animMs * 1.5; easing.type: Easing.OutCubic } }
        Behavior on width { NumberAnimation { duration: Theme.animMs * 1.5; easing.type: Easing.OutCubic } }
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
                    model: root.sources
                    Rectangle {
                        required property var modelData
                        readonly property bool on: modelData.id === root.sourceId
                        width: tabText.implicitWidth + 20; height: 22
                        radius: height / 2
                        color: on ? Theme.accent : Theme.transparentize(Theme.surface, 0.3)
                        Behavior on color { ColorAnimation { duration: Theme.animMs } }
                        Text {
                            id: tabText
                            anchors.centerIn: parent
                            text: parent.modelData.name
                            color: parent.on ? Theme.onAccent : Theme.subtext
                            font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: { list.placed = false; root.sourceWanted(parent.modelData.id) }
                        }
                    }
                }
                // The screen-shape filter (online only).
                Rectangle {
                    visible: root.online
                    width: fitText.implicitWidth + 20; height: 22
                    radius: height / 2
                    color: "transparent"
                    border.width: 1
                    border.color: root.fitScreen ? Theme.accent : Theme.transparentize(Theme.text, 0.75)
                    Text {
                        id: fitText
                        anchors.centerIn: parent
                        text: (root.fitScreen ? "◆ " : "◇ ") + (root.ratioLabel || "screen") + " only"
                        color: root.fitScreen ? Theme.text : Theme.subtext
                        font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                    }
                    MouseArea { anchors.fill: parent; onClicked: root.fitToggled() }
                }
            }

            // Search box (sources that can search).
            Rectangle {
                id: searchBox
                visible: root.online && root.searchable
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
                    text: root.sourceId === "konachan" ? "/  tags, exact (landscape, sky…)"
                        : root.sourceId === "github" ? "/  folder or file name (anime, nord…)"
                        : "/  search (empty: top list)"
                    color: Theme.subtext
                    font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onClicked: search.forceActiveFocus() }
            }

            Text {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Math.min(implicitWidth, parent.width - (searchBox.visible ? searchBox.x + searchBox.width : tabs.width) - 24)
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideLeft
                text: root.task ? root.task.label + (root.task.value >= 0 ? "  " + Math.round(root.task.value * 100) + "%" : "")
                      : root.status || (list.count === 0 ? (root.online ? "" : "No images in " + root.folders.join(" or "))
                      : root.online ? "Enter apply · s save · f shape · Tab source"
                      : "Enter apply · r random · Tab source")
                color: root.task ? Theme.text : Theme.subtext
                font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
            }
        }

        // Along the panel's bottom edge while something downloads or caches.
        ProgressLine {
            visible: root.task !== null
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                      leftMargin: Theme.islandRadius; rightMargin: Theme.islandRadius; bottomMargin: 5 }
            height: 3
            value: root.task ? root.task.value : -1
        }

        // ── The preview (↑ opens, ↓ closes) ───────────────────
        Timer {
            id: detailsDelay
            interval: 350
            onTriggered: if (root.previewing && root.selected) root.detailsWanted(root.selected)
        }
        Item {
            id: preview
            anchors { top: header.bottom; bottom: list.top; left: parent.left; right: parent.right
                      margins: 14 }
            visible: opacity > 0
            opacity: root.previewing && height > 120 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
            clip: true

            Rectangle {
                id: frame
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom; right: info.left; rightMargin: 14 }
                radius: Theme.islandRadius
                color: Qt.rgba(0, 0, 0, 0.35)
                clip: true
                // The card's thumbnail first, the large image over it once loaded.
                Image {
                    anchors.fill: parent
                    source: root.previewing && root.selected ? root.selected.thumb : ""
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    visible: big.status !== Image.Ready
                }
                Image {
                    id: big
                    anchors.fill: parent
                    source: root.previewing && root.selected ? root.selected.preview : ""
                    sourceSize: Qt.size(width * 1.5, height * 1.5)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.animMs } }
                }
                ProgressLine {
                    visible: big.status === Image.Loading
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                    height: 3
                    value: big.progress > 0 ? big.progress : -1
                }
            }

            // Details and tags.
            Flickable {
                id: info
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: Math.min(380, parent.width * 0.3)
                contentHeight: infoCol.height
                clip: true
                Column {
                    id: infoCol
                    width: info.width
                    spacing: 10
                    readonly property var e: root.selected
                    readonly property var m: e && e.meta ? e.meta : ({})
                    Text {
                        width: parent.width
                        text: infoCol.e ? infoCol.e.name : ""
                        color: Theme.text
                        wrapMode: Text.WrapAnywhere
                        font.family: Theme.font; font.pixelSize: Theme.fontSize; font.bold: true
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        color: Theme.subtext
                        font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                        lineHeight: 1.3
                        text: {
                            const e = infoCol.e, m = infoCol.m
                            if (!e) return ""
                            return [
                                e.source,
                                e.detail,
                                Wall.humanSize(m.size),
                                m.category ? "category: " + m.category : "",
                                m.author ? "by " + m.author : "",
                                m.score ? "score " + m.score : "",
                                m.views ? m.views + " views · " + (m.favorites | 0) + " favourites" : "",
                                !e.url ? e.path : "",
                            ].filter(Boolean).join("\n")
                        }
                    }
                    Text {
                        visible: !!infoCol.m.source
                        width: parent.width
                        text: "source: " + (infoCol.m.source || "")
                        color: Theme.subtext
                        elide: Text.ElideMiddle
                        font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                    }
                    Text {
                        visible: root.online
                        text: root.selectedTags.length ? "Tags" + (root.searchable ? " · click to search" : "")
                              : root.sourceId === "wallhaven" ? "Tags · loading…" : "No tags"
                        color: Theme.subtext
                        font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                    }
                    Flow {
                        width: parent.width
                        spacing: 5
                        Repeater {
                            model: root.selectedTags
                            Rectangle {
                                required property string modelData
                                width: Math.min(tagText.implicitWidth + 16, info.width); height: 20
                                radius: height / 2
                                color: tagMouse.containsMouse ? Theme.accent : Theme.transparentize(Theme.surface, 0.3)
                                Text {
                                    id: tagText
                                    anchors.centerIn: parent
                                    width: Math.min(implicitWidth, info.width - 16)
                                    elide: Text.ElideRight
                                    text: parent.modelData.replace(/_/g, " ")
                                    color: tagMouse.containsMouse ? Theme.onAccent : Theme.text
                                    font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                                }
                                MouseArea {
                                    id: tagMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    enabled: root.searchable
                                    onClicked: { list.placed = false; root.searched(parent.modelData); list.forceActiveFocus() }
                                }
                            }
                        }
                    }
                    Text {
                        width: parent.width
                        topPadding: 6
                        wrapMode: Text.WordWrap
                        text: "↓ close · ←/→ browse · Enter apply" + (root.online ? " · s save" : "")
                        color: Theme.subtext
                        font.family: Theme.font; font.pixelSize: Theme.fontSizeSmall
                    }
                }
            }
        }

        // ── The cards ─────────────────────────────────────────
        ListView {
            id: list
            anchors { bottom: parent.bottom; bottomMargin: 14; left: parent.left; right: parent.right
                      leftMargin: 14 + root.lean / 2; rightMargin: 14 + root.lean / 2 }
            height: root.cardH
            orientation: ListView.Horizontal
            spacing: 10
            focus: true
            // One row per entry; the card reads root.entries[index]. A new page
            // only appends rows, so the view stays where it is (a plain array
            // model would rebuild and jump back to the start).
            model: ListModel { id: rows }
            property var ids: []
            function sync() {
                const e = root.entries
                const old = ids
                const extends_ = old.length > 0 && e.length >= old.length
                                 && e[0].id === old[0] && e[old.length - 1].id === old[old.length - 1]
                if (!extends_) rows.clear()
                for (let i = rows.count; i < e.length; i++) rows.append({})
                ids = e.map(x => x.id)
            }
            Connections { target: root; function onEntriesChanged() { list.sync() } }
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
            Component.onCompleted: { sync(); showCurrent() }
            onCountChanged: { if (count === 0) placed = false; showCurrent() }
            // Fetch the next page before the end comes into view.
            onCurrentIndexChanged: {
                if (root.online && count > 0 && currentIndex >= count - 6) root.moreWanted()
                if (root.previewing) detailsDelay.restart()
            }

            Keys.onPressed: e => {
                if (e.key === Qt.Key_Up && count > 0) { root.previewing = true; detailsDelay.restart() }
                else if ((e.key === Qt.Key_Down || e.key === Qt.Key_Escape) && root.previewing) root.previewing = false
                else if (e.key === Qt.Key_Escape) root.dismissed()
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) apply(currentIndex)
                else if (e.key === Qt.Key_L) incrementCurrentIndex()
                else if (e.key === Qt.Key_H) decrementCurrentIndex()
                else if (e.key === Qt.Key_R && count > 0) apply(Math.floor(Math.random() * count))
                else if (e.key === Qt.Key_Tab) { placed = false; root.sourceCycled(1) }
                else if (e.key === Qt.Key_Backtab) { placed = false; root.sourceCycled(-1) }
                else if (e.key === Qt.Key_F && root.online) root.fitToggled()
                else if (e.key === Qt.Key_Slash && root.online && root.searchable) search.forceActiveFocus()
                else if (e.key === Qt.Key_S && root.online && currentIndex >= 0) root.saveWanted(root.entries[currentIndex])
                else return
                e.accepted = true
            }
            function apply(i) { if (i >= 0 && i < count) root.chosen(root.entries[i]) }

            delegate: Item {
                id: cell
                required property int index
                readonly property var modelData: root.entries[index] ?? ({ thumb: "", name: "", detail: "", path: "" })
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
