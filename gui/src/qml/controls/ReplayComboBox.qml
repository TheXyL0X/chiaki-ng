import QtQuick
import QtQuick.Controls as QQC
import ".."

// Liste déroulante style Replay (utilisée dans les Réglages).
// Reprend la navigation clavier/manette des autres contrôles de settings.
QQC.ComboBox {
    id: control
    property bool firstInFocusChain: false
    property bool lastInFocusChain: false
    property bool sendOutput: false

    hoverEnabled: true
    implicitHeight: 42
    implicitWidth: 240
    font.pixelSize: Theme.body
    leftPadding: 14
    rightPadding: 38
    topPadding: 0
    bottomPadding: 0

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Up:
            if (!popup.visible) {
                let item = nextItemInFocusChain(false);
                if (!firstInFocusChain && item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Down:
            if (!popup.visible) {
                let item = nextItemInFocusChain();
                if (!lastInFocusChain && item)
                    item.forceActiveFocus(Qt.TabFocusReason);
                event.accepted = true;
            }
            break;
        case Qt.Key_Return:
            if (popup.visible) {
                activated(highlightedIndex);
                popup.close();
            } else {
                popup.open();
            }
            event.accepted = true;
            break;
        }
    }

    Keys.onReleased: (event) => {
        if (event.key === Qt.Key_Return)
            event.accepted = true;
    }

    contentItem: Text {
        text: control.displayText
        font: control.font
        color: control.enabled ? Theme.text : Theme.textFaint
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    indicator: Text {
        x: control.width - width - 14
        y: control.topPadding + (control.availableHeight - height) / 2
        text: "▾"
        color: control.enabled ? Theme.accent : Theme.textFaint
        font.pixelSize: 13
    }

    background: Rectangle {
        radius: Theme.radiusSmall
        color: !control.enabled ? "#0D131A"
               : ((control.popup.visible || control.hovered) ? Theme.surfaceActive : Theme.surfaceHover)
        border.width: 1
        border.color: !control.enabled ? Theme.border
                      : ((control.visualFocus || control.popup.visible) ? Theme.accent
                         : (control.hovered ? Theme.borderStrong : Theme.border))
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on border.color { ColorAnimation { duration: 120 } }
    }

    delegate: QQC.ItemDelegate {
        id: itemDelegate
        required property var modelData
        required property int index
        width: ListView.view ? ListView.view.width : control.width
        height: 38
        hoverEnabled: true
        highlighted: control.highlightedIndex === index

        contentItem: Text {
            leftPadding: 12
            rightPadding: 12
            text: itemDelegate.modelData !== undefined && itemDelegate.modelData !== null ? itemDelegate.modelData : ""
            font: control.font
            color: itemDelegate.highlighted ? Theme.text : Theme.textMuted
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: 8
            color: itemDelegate.highlighted ? Theme.accentSoft
                   : (itemDelegate.hovered ? Theme.surfaceHover : "transparent")
            Behavior on color { ColorAnimation { duration: 100 } }
        }
    }

    popup: QQC.Popup {
        id: popupRoot
        y: control.height + 6
        x: (control.width - width) / 2
        width: Math.max(control.width, 420)
        implicitHeight: Math.min(360, Math.max(44, popupList.contentHeight + 12))
        padding: 6

        background: Rectangle {
            radius: Theme.radiusSmall + 2
            color: "#0D141D"
            border.width: 1
            border.color: Theme.borderStrong
        }

        contentItem: ListView {
            id: popupList
            clip: true
            implicitHeight: contentHeight
            model: control.popup.visible ? control.delegateModel : null
            currentIndex: control.highlightedIndex
            boundsBehavior: Flickable.StopAtBounds
            QQC.ScrollIndicator.vertical: QQC.ScrollIndicator { }
        }
    }

    HoverHandler {
        cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
    }
}
