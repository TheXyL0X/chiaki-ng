import QtQuick
import QtQuick.Controls as QQC
import ".."

// Bouton style Replay, utilisé dans les Réglages.
QQC.Button {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false
    property bool accent: false
    property bool danger: false

    hoverEnabled: true
    implicitHeight: 40
    leftPadding: 16
    rightPadding: 16
    font.pixelSize: Theme.body
    font.weight: Font.DemiBold

    contentItem: Text {
        text: control.text
        color: !control.enabled ? Theme.textFaint
               : ((control.accent || control.danger) ? "#FFFFFF" : Theme.text)
        font: control.font
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    background: Rectangle {
        radius: Theme.radiusSmall
        color: control.accent
               ? (control.down ? Theme.accentPress : (control.hovered ? Theme.accentHover : Theme.accent))
               : control.danger
                 ? ((control.hovered || control.down) ? "#3A1A1D" : Theme.surfaceHover)
                 : (control.down ? Theme.surfaceActive : (control.hovered ? Theme.surfaceActive : Theme.surfaceHover))
        border.width: control.visualFocus ? 2 : 1
        border.color: control.visualFocus
                      ? (control.accent ? "#FFFFFF" : Theme.accent)
                      : control.accent
                        ? "transparent"
                        : control.danger
                          ? (control.hovered ? Theme.danger : "#5A2A2E")
                          : (control.hovered ? Theme.accent : Theme.borderStrong)
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }
    }

    opacity: enabled ? 1.0 : 0.55

    Component.onDestruction: {
        if (visualFocus) {
            let item = nextItemInFocusChain();
            if (item)
                item.forceActiveFocus(Qt.TabFocusReason);
        }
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
            if (visualFocus)
                clicked();
            event.accepted = true;
            break;
        }
    }

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
