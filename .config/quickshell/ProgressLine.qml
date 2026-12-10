import QtQuick

// A thin progress bar. value 0..1 fills it; below 0 (unknown) a short
// segment sweeps across instead.
Rectangle {
    id: bar
    property real value: -1
    readonly property bool known: value >= 0

    implicitHeight: 4
    radius: height / 2
    color: Theme.transparentize(Theme.text, 0.85)
    clip: true

    Rectangle {
        id: fill
        height: parent.height
        radius: parent.radius
        color: Theme.accent
        width: bar.known ? Math.max(height, bar.width * bar.value) : bar.width * 0.25
        x: bar.known ? 0 : sweep.x
        Behavior on width { enabled: bar.known; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    }
    QtObject { id: sweep; property real x: 0 }
    SequentialAnimation {
        running: !bar.known && bar.visible
        loops: Animation.Infinite
        NumberAnimation { target: sweep; property: "x"; from: -bar.width * 0.25; to: bar.width; duration: 1100; easing.type: Easing.InOutQuad }
    }
}
