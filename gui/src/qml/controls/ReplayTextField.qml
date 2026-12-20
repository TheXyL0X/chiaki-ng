import QtQuick
import QtQuick.Controls as QQC
import ".."

// Champ de saisie style Replay, utilisé dans les Réglages.
QQC.TextField {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false
    property bool error: false

    readOnly: true
    hoverEnabled: true
    implicitHeight: 42
    implicitWidth: 240
    font.pixelSize: Theme.body
    color: control.enabled ? Theme.text : Theme.textFaint
    placeholderTextColor: Theme.textFaint
    selectionColor: Theme.accent
    selectedTextColor: "#FFFFFF"
    leftPadding: 14
    rightPadding: 14
    verticalAlignment: TextInput.AlignVCenter

    background: Rectangle {
        radius: Theme.radiusSmall
        color: control.readOnly ? Theme.surfaceHover : Theme.surfaceActive
        border.width: 1
        border.color: control.error ? Theme.danger
                      : (!control.enabled ? Theme.border
                         : (control.activeFocus ? Theme.accent : Theme.border))
        Behavior on border.color { ColorAnimation { duration: 120 } }
    }

    onActiveFocusChanged: {
        if (!activeFocus)
            readOnly = true;
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!firstInFocusChain && readOnly) {
                let item = nextItemInFocusChain(false);
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if (!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!lastInFocusChain && readOnly) {
                let item = nextItemInFocusChain();
                if (item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                if (!sendOutput)
                    event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (readOnly) {
                readOnly = false;
                Qt.inputMethod.show();
                event.accepted = true;
            } else {
                readOnly = true;
                editingFinished();
                event.accepted = true;
            }
            break;
        case Qt.Key_Escape:
            if (!readOnly) {
                readOnly = true;
                editingFinished();
                event.accepted = true;
            }
            break;
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: parent.readOnly
        cursorShape: parent.enabled ? Qt.IBeamCursor : Qt.ArrowCursor
        onClicked: {
            parent.forceActiveFocus(Qt.TabFocusReason);
            parent.readOnly = false;
            Qt.inputMethod.show();
        }
    }
}
