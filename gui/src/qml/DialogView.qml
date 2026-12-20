import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

Item {
    id: dialog
    property alias header: headerLabel.text
    property alias title: titleLabel.text
    property alias buttonText: okButton.text
    property alias buttonEnabled: okButton.enabled
    // When false, the OK button is not shown in the top bar but in a footer bar
    // below the form (nicer on wide screens).
    property bool buttonInToolbar: true
    property bool buttonVisible: true
    property Item restoreFocusItem
    default property Item mainItem: null

    signal accepted()
    signal rejected()

    function close() {
        root.closeDialog();
    }

    Keys.onEscapePressed: close()

    Keys.onMenuPressed: {
        if (okButton.enabled)
            okButton.clicked()
    }

    StackView.onDeactivating: {
        restoreFocusItem = Window.window.activeFocusItem;
    }

    StackView.onActivated: {
        if (!restoreFocusItem) {
            let item = mainItem.nextItemInFocusChain();
            if (item)
                item.forceActiveFocus(Qt.TabFocusReason);
        } else {
            restoreFocusItem.forceActiveFocus(Qt.TabFocusReason);
            restoreFocusItem = null;
        }
    }

    onMainItemChanged: {
        if (mainItem) {
            mainItem.parent = contentItem;
            mainItem.anchors.fill = contentItem;
        }
    }

    ToolBar {
        id: toolBar
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
        }
        height: 76
        background: Rectangle { color: "transparent" }

        RowLayout {
            anchors {
                fill: parent
                leftMargin: 20
                rightMargin: 20
            }

            Button {
                id: backButton
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                Layout.alignment: Qt.AlignVCenter
                flat: true
                hoverEnabled: true
                text: "❮"
                font.pixelSize: 16
                focusPolicy: Qt.NoFocus
                onClicked: {
                    dialog.rejected();
                    dialog.close();
                }
                contentItem: Text {
                    text: backButton.text
                    color: Theme.text
                    font: backButton.font
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: backButton.hovered ? Theme.surfaceHover : "transparent"
                    border.width: 1
                    border.color: backButton.hovered ? Theme.border : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }

            Item { Layout.fillWidth: true }

            Button {
                id: okButton
                Layout.fillHeight: true
                flat: true
                padding: 30
                font.pixelSize: 25
                focusPolicy: Qt.NoFocus
                visible: dialog.buttonInToolbar && dialog.buttonVisible
                Material.roundedScale: Material.SmallScale
                onClicked: dialog.accepted()
                icon.source: "qrc:/icons/check-24px.svg";
                icon.width: 50
                icon.height: 50
            }
        }

        Label {
            id: titleLabel
            anchors.centerIn: parent
            horizontalAlignment: Qt.AlignHCenter
            verticalAlignment: Qt.AlignVCenter
            color: Theme.text
            font.bold: true
            font.pixelSize: 22
        }

        Label {
            id: headerLabel
            anchors {
                right: parent.right
                rightMargin: 24
                verticalCenter: parent.verticalCenter
            }
            visible: text.length > 0
            horizontalAlignment: Qt.AlignRight
            verticalAlignment: Qt.AlignVCenter
            color: Theme.textMuted
            font.pixelSize: Theme.small
            elide: Text.ElideRight
            width: Math.min(implicitWidth, parent.width * 0.42)
        }
    }

    Item {
        id: contentItem
        anchors {
            top: toolBar.bottom
            left: parent.left
            right: parent.right
            bottom: footerBar.visible ? footerBar.top : parent.bottom
        }
    }

    // Footer action bar, used when the OK button is not in the top bar.
    ToolBar {
        id: footerBar
        visible: !dialog.buttonInToolbar && dialog.buttonVisible
        height: 90
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        background: Rectangle { color: Theme.bgGlow; Rectangle { anchors.top: parent.top; width: parent.width; height: 1; color: Theme.border } }

        RowLayout {
            anchors { fill: parent; leftMargin: 28; rightMargin: 28 }
            Item { Layout.fillWidth: true }
            Button {
                id: footerButton
                Layout.preferredHeight: 52
                Layout.preferredWidth: Math.max(240, footerButton.implicitWidth)
                focusPolicy: Qt.NoFocus
                enabled: okButton.enabled
                text: okButton.text
                icon.source: okButton.icon.source
                icon.width: 24
                icon.height: 24
                font.pixelSize: 18
                font.weight: Font.DemiBold
                onClicked: dialog.accepted()
                contentItem: Row {
                    id: footerContent
                    spacing: 10
                    anchors.centerIn: parent
                    Image {
                        readonly property int size: 24
                        width: size
                        height: size
                        source: footerButton.icon.source
                        sourceSize: Qt.size(width, height)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: footerButton.icon.source.toString() !== ""
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: footerButton.text
                        color: "#FFFFFF"
                        opacity: footerButton.enabled ? 1.0 : 0.5
                        font: footerButton.font
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                background: Rectangle {
                    radius: 10
                    color: footerButton.enabled ? (footerButton.hovered ? Theme.accentHover : Theme.accent) : Theme.surfaceActive
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
            }
        }
    }
}
