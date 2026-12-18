import QtQuick
import QtQuick.Controls as QQC
import ".."

// Interrupteur (pastille) style Replay, utilisé dans les Réglages.
QQC.CheckBox {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false

    hoverEnabled: true
    padding: 0
    implicitWidth: 46
    implicitHeight: 26

    contentItem: Item {
        implicitWidth: 0
        implicitHeight: 0
    }

    indicator: Rectangle {
        x: control.leftPadding
        y: control.topPadding + (control.availableHeight - height) / 2
        width: 46
        height: 26
        radius: 13
        color: control.checked ? Theme.accent
               : (!control.enabled ? "#0D131A" : (control.hovered ? Theme.surfaceActive : Theme.border))
        border.width: control.visualFocus ? 2 : 1
        border.color: !control.enabled ? Theme.border
                      : (control.visualFocus ? "#FFFFFF"
                         : (control.checked ? (control.hovered ? Theme.accentHover : Theme.accent)
                            : (control.hovered ? Theme.accent : Theme.borderStrong)))

        Rectangle {
            x: control.checked ? parent.width - width - 3 : 3
            y: 3
            width: 20
            height: 20
            radius: 10
            color: control.checked ? "#FFFFFF" : Theme.textMuted
            Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }

        Behavior on color { ColorAnimation { duration: 130 } }
        Behavior on border.color { ColorAnimation { duration: 130 } }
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
        case Qt.Key_Return:
            if (visualFocus) {
                toggle();
                clicked();
            }
            event.accepted = true;
            break;
        }
    }

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
