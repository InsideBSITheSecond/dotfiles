import Quickshell
import QtQuick
import QtQuick.Layouts

Scope {
  Variants {
    model: Quickshell.screens

    PanelWindow {
      id: barRoot
      required property var modelData
      screen: modelData
      implicitHeight: Theme.islandHeight + 8
      color: Theme.panel

      anchors {
        top: true
        left: true
        right: true
      }

      Island {
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter

        Username { color: Theme.subtext }
        WindowName {
          screen: barRoot.screen
          Layout.maximumWidth: 480
          elide: Text.ElideRight
        }
      }

      Island {
        anchors.centerIn: parent
        padding: 3

        Workspace { screen: barRoot.screen }
      }

      Island {
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter

        MediaWidget {}
        VolumeWidget {
          step: 0.05
          maxVolume: 1.5
        }
        SysTray { monochromeIcons: true }
        ClockWidget {}
        PowerDrawer {}
      }

      BottomBar { screen: barRoot.modelData }
    }
  }
}
