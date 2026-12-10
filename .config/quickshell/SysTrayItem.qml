import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects

MouseArea {
    id: root
    required property SystemTrayItem item
    property bool monochrome: true

    // The menu opens away from the screen edge the bar's window sits on.
    readonly property var window: root.QsWindow.window
    readonly property bool barAtBottom: !!window && window.anchors.bottom && !window.anchors.top

    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    implicitWidth: 25
    implicitHeight: 25

    onClicked: event => {
        if (event.button === Qt.LeftButton)
            item.activate()
        else if (event.button === Qt.RightButton && item.hasMenu)
            menu.open()
        event.accepted = true
    }

    QsMenuAnchor {
        id: menu
        menu: root.item.menu
        anchor.item: root
        anchor.rect.y: root.barAtBottom ? 0 : Math.round(root.height)
        anchor.rect.width: Math.round(root.width)
        anchor.edges: root.barAtBottom ? Edges.Top : Edges.Bottom
        anchor.gravity: root.barAtBottom ? Edges.Top : Edges.Bottom
    }

    IconImage {
        id: trayIcon
        visible: !root.monochrome
        source: root.item.icon
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
    }

    Loader {
        active: root.monochrome
        anchors.fill: trayIcon
        sourceComponent: Item {
            Desaturate {
                id: desaturatedIcon
                visible: false // drawn through the overlay below
                anchors.fill: parent
                source: trayIcon
                desaturation: 0.8
            }
            ColorOverlay {
                anchors.fill: desaturatedIcon
                source: desaturatedIcon
                color: Theme.transparentize(Theme.text, 0.9)
            }
        }
    }

    // A separate popup window: a Controls ToolTip would be drawn inside the
    // 35px bar, on top of the icon, and swallow its clicks.
    PopupWindow {
        anchor.item: root
        anchor.rect.y: root.barAtBottom ? -4 : Math.round(root.height) + 4
        anchor.rect.width: Math.round(root.width)
        anchor.edges: root.barAtBottom ? Edges.Top : Edges.Bottom
        anchor.gravity: root.barAtBottom ? Edges.Top : Edges.Bottom
        visible: root.containsMouse && !menu.visible
        color: "transparent"
        implicitWidth: label.implicitWidth + 20
        implicitHeight: label.implicitHeight + 10

        Rectangle {
            anchors.fill: parent
            radius: Theme.rounding
            color: Theme.tooltip

            StyledText {
                id: label
                anchors.centerIn: parent
                text: root.item.tooltipDescription.length > 0
                    ? `${root.item.id} • ${root.item.tooltipDescription}`
                    : root.item.id
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.onTooltip
            }
        }
    }
}
