import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ToolTip {
    id: root
    property string content
    property bool extraVisibleCondition: true
    property bool alternativeVisibleCondition: false
    property bool internalVisibleCondition: {
        const ans = (extraVisibleCondition && (parent.hovered === undefined || parent?.hovered)) || alternativeVisibleCondition
        return ans
    }
    verticalPadding: 5
    horizontalPadding: 10    
    opacity: internalVisibleCondition ? 1 : 0
    visible: opacity > 0

    Behavior on opacity {
        NumberAnimation { duration: Theme.animMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.animCurve }
    }

    background: null
    
    contentItem: Item {
        id: contentItemBackground
        implicitWidth: tooltipTextObject.width + 2 * root.horizontalPadding
        implicitHeight: tooltipTextObject.height + 2 * root.verticalPadding

        Rectangle {
            id: backgroundRectangle
            anchors.bottom: contentItemBackground.bottom
            anchors.horizontalCenter: contentItemBackground.horizontalCenter
            color: Theme.tooltip
            radius: Theme.rounding
            width: internalVisibleCondition ? (tooltipTextObject.width + 2 * padding) : 0
            height: internalVisibleCondition ? (tooltipTextObject.height + 2 * padding) : 0
            clip: true

            Behavior on width {
                NumberAnimation { duration: Theme.animMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.animCurve }
            }
            Behavior on height {
                NumberAnimation { duration: Theme.animMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.animCurve }
            }

            StyledText {
                id: tooltipTextObject
                anchors.centerIn: parent
                text: content
                font.pixelSize: Theme.fontSizeSmall
                font.hintingPreference: Font.PreferNoHinting // Prevent shaky text
                color: Theme.onTooltip
                wrapMode: Text.Wrap
            }
        }   
    }
}