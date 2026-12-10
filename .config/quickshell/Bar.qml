import Quickshell
import QtQuick
import QtQuick.Layouts

import Quickshell.Services.SystemTray
import Quickshell.DBusMenu

Scope {
  Variants {
    id: bar
    model: Quickshell.screens

    PanelWindow {
      id: barRoot
      property var modelData
      screen: modelData
      implicitHeight: 35

      color: Theme.panel

      anchors {
        top: true
        left: true
        right: true
      }


      RowLayout {

        anchors.fill: parent
        spacing: 6

        Rectangle {
          id: barLeft
          color: Theme.surface
          Layout.fillWidth: true
          Layout.preferredHeight: 150

          RowLayout {
            Username {
              id: username
              color: Theme.text
            }

            WindowName {
              color: Theme.text
              screen: barRoot.screen
            }
          }
          
        }

        Rectangle {
          id: barCenter
          color: Theme.surface
          Layout.fillWidth: true
          Layout.fillHeight: true

          Workspace {
            screen: barRoot.screen
            color: Theme.text
          }
        }

        Rectangle {
          id: barRight
          color: Theme.surface
          Layout.preferredWidth: 650
          Layout.preferredHeight: 150

          RowLayout {
            VolumeWidget {
              step: 0.05
              maxVolume: 1.5
            }

            SysTray {
              vertical: false
              monochromeIcons: true
              Layout.fillHeight: false
              Layout.fillWidth: true
            }

            ClockWidget {
              id: clock
              color: Theme.text
              
            }

            PowerDrawer {
              pad: 6
              gap: 10
              animMs: 500
              //leaderText: "⏻"
            }
          }
        }
      }

      BottomBar {
        //property var modelData
        screen: modelData
      }
    }
  }
}