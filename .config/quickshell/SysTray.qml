import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray

Item {
    id: root
    implicitWidth: gridLayout.implicitWidth
    implicitHeight: gridLayout.implicitHeight

    property bool vertical: false
    property bool monochromeIcons: true

    GridLayout {
        id: gridLayout
        columns: root.vertical ? 1 : -1
        anchors.fill: parent
        rowSpacing: 6
        columnSpacing: 8

        Repeater {
            model: SystemTray.items
            delegate: SysTrayItem {
                required property SystemTrayItem modelData
                item: modelData
                monochrome: root.monochromeIcons
                Layout.alignment: Qt.AlignVCenter
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter
            color: Theme.subtext
            text: ":3"
        }
    }
}
