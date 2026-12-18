import QtQuick
import QtQuick.Controls as QQC
import ".."

// Curseur style Replay, utilisé dans les Réglages.
QQC.Slider {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false

    hoverEnabled: true
    implicitWidth: 240
    implicitHeight: 36

    background: Rectangle {
        x: control.leftPadding
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: control.availableWidth
        height: 4
        radius: 2
        color: Theme.border

        Rectangle {
            width: Math.max(0, Math.min(parent.width, control.visualPosition * parent.width))
            height: parent.height
            radius: 2
            color: control.enabled ? Theme.accent : Theme.textFaint
        }
    }

    handle: Rectangle {
        x: control.leftPadding + control.visualPosition * (control.availableWidth - width)
        y: control.topPadding + control.availableHeight / 2 - height / 2
        width: 18
        height: 18
        radius: 9
        color: !control.enabled ? Theme.textFaint : (control.pressed ? Theme.accentPress : Theme.accent)
        border.width: 2
        border.color: control.visualFocus ? "#FFFFFF" : "#0D141D"
        Behavior on color { ColorAnimation { duration: 100 } }
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!firstInFocusChain) {
                let item = nextItemInFocusChain(false);
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if (!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!lastInFocusChain) {
                let item = nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if (!sendOutput)
                    event.accepted = true;
            }
            break;
        }
    }

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
