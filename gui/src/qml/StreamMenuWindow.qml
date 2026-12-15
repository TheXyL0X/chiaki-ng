import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Window

import org.streetpea.chiaking

Window {
    id: streamMenuWindow

    property bool open: false
    property bool closing: false

    signal closeRequested()
    signal displaySettingsRequested()
    signal placeboSettingsRequested()
    signal mainViewRequested()
    signal closeAnimationFinished()

    visible: open || closing
    flags: Qt.Tool | Qt.FramelessWindowHint
    color: "transparent"
    modality: Qt.NonModal

    function focusInitialItem() {
        requestActivate();
        closeButton.forceActiveFocus(Qt.TabFocusReason);
    }

    onVisibleChanged: {
        if (visible)
            focusTimer.restart();
    }

    onActiveChanged: {
        if (active && visible)
            focusTimer.restart();
    }

    Shortcut {
        sequence: StandardKey.Cancel
        onActivated: streamMenuWindow.closeRequested()
    }

    Shortcut {
        sequence: "Ctrl+O"
        onActivated: {
            if (streamMenuWindow.open)
                streamMenuWindow.closeRequested();
        }
    }

    Behavior on y {
        NumberAnimation {
            id: menuAnimation
            duration: 250
            onRunningChanged: {
                if (!running && !streamMenuWindow.open)
                    streamMenuWindow.closeAnimationFinished();
            }
        }
    }

    Timer {
        id: focusTimer
        interval: 0
        repeat: false
        onTriggered: {
            if (streamMenuWindow.visible)
                streamMenuWindow.focusInitialItem();
        }
    }

    // Bouton du menu in-game
    component MenuButton: ToolButton {
        id: mb
        padding: 12
        leftPadding: 14
        rightPadding: 14
        font.pixelSize: 13
        focusPolicy: Qt.StrongFocus
        activeFocusOnTab: true
        Keys.onEscapePressed: streamMenuWindow.closeRequested()
        contentItem: Text {
            text: mb.text
            color: mb.checked ? "#FFFFFF" : (mb.enabled ? Theme.textMuted : Theme.textFaint)
            font.pixelSize: 13
            font.weight: mb.checked ? Font.DemiBold : Font.Normal
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: Theme.radiusSmall
            color: mb.checked ? Theme.accentSoft
                   : (mb.down || mb.activeFocus ? Theme.surfaceHover : "transparent")
            border.width: 1
            border.color: mb.checked ? Theme.accent
                          : (mb.activeFocus ? Theme.borderStrong : "transparent")
            Behavior on color { ColorAnimation { duration: 100 } }
        }
    }

    FocusScope {
        anchors.fill: parent
        focus: true
        Keys.onMenuPressed: streamMenuWindow.closeRequested()
        Keys.onEscapePressed: streamMenuWindow.closeRequested()

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#66000000" }
                GradientStop { position: 0.35; color: "#22000000" }
                GradientStop { position: 1.0; color: "#88080B10" }
            }
        }

        // ------------------------------------------------------- nom + etat
        Rectangle {
            id: titleCard
            anchors {
                top: parent.top
                left: parent.left
                margins: 24
            }
            radius: Theme.radius
            color: "#D90C1119"
            border.width: 1
            border.color: Theme.border
            implicitWidth: titleColumn.implicitWidth + 40
            implicitHeight: titleColumn.implicitHeight + 28

            ColumnLayout {
                id: titleColumn
                anchors.centerIn: parent
                spacing: 2
                Label {
                    id: consoleNameLabel
                    text: {
                        if (!Chiaki.session)
                            return "";
                        if (Chiaki.session.connected)
                            return qsTr("Connected to <b>%1</b>").arg(Chiaki.settings.streamerMode ? qsTr("hidden") : Chiaki.session.host);
                        return qsTr("Connecting to <b>%1</b>").arg(Chiaki.settings.streamerMode ? qsTr("hidden") : Chiaki.session.host);
                    }
                    color: Theme.text
                    font.pixelSize: Theme.body
                }
                Label {
                    text: Chiaki.session && Chiaki.session.connected ? qsTr("Active session") : qsTr("Starting stream…")
                    color: Theme.textFaint
                    font.pixelSize: Theme.tiny
                    visible: !!Chiaki.session
                }
            }
        }

        // ------------------------------------------------------- stats
        Rectangle {
            id: statsCard
            visible: !!Chiaki.session
            anchors {
                top: parent.top
                right: parent.right
                margins: 24
            }
            radius: Theme.radius
            color: "#D90C1119"
            border.width: 1
            border.color: Theme.border
            implicitWidth: statsRow.implicitWidth + 40
            implicitHeight: 78

            RowLayout {
                id: statsRow
                anchors.centerIn: parent
                spacing: 26

                ColumnLayout {
                    spacing: 0
                    Label {
                        text: visible && Chiaki.session ? Chiaki.session.measuredBitrate.toFixed(1) : "0.0"
                        color: Theme.accent
                        font.pixelSize: 24
                        font.weight: Font.DemiBold
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Label {
                        text: "Mb/s"
                        color: Theme.textFaint
                        font.pixelSize: Theme.tiny
                        Layout.alignment: Qt.AlignHCenter
                    }
                }

                ColumnLayout {
                    spacing: 0
                    Label {
                        text: visible ? "%1".arg((((Chiaki.session && isFinite(Chiaki.session.averagePacketLoss)) ? Chiaki.session.averagePacketLoss : 0) * 100).toFixed(1)) + "%" : "0%" 
                        color: (Chiaki.session && Chiaki.session.averagePacketLoss > 0.01) ? Theme.danger : Theme.text
                        font.pixelSize: 24
                        font.weight: Font.DemiBold
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Label {
                        text: qsTr("loss")
                        color: Theme.textFaint
                        font.pixelSize: Theme.tiny
                        Layout.alignment: Qt.AlignHCenter
                    }
                }

                ColumnLayout {
                    spacing: 0
                    Label {
                        id: droppedFramesLabel
                        text: visible ? Chiaki.window.droppedFrames : ""
                        color: Chiaki.window.droppedFrames ? Theme.warning : Theme.text
                        font.pixelSize: 24
                        font.weight: Font.DemiBold
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Label {
                        text: qsTr("dropped frames")
                        color: Theme.textFaint
                        font.pixelSize: Theme.tiny
                        Layout.alignment: Qt.AlignHCenter
                    }
                }
            }
        }

        // ------------------------------------------------------- barre du bas
        Rectangle {
            id: bar
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
                bottomMargin: 24
            }
            height: 76
            width: Math.min(parent.width - 48, barRow.implicitWidth + 44)
            radius: Theme.radius
            color: "#E60C1119"
            border.width: 1
            border.color: Theme.border

            RowLayout {
                id: barRow
                anchors {
                    fill: parent
                    leftMargin: 18
                    rightMargin: 18
                }
                spacing: 10

                ToolButton {
                    id: closeButton
                    text: "×"
                    padding: 6
                    implicitWidth: 44
                    implicitHeight: 44
                    font.pixelSize: 28
                    down: activeFocus
                    activeFocusOnTab: true
                    onClicked: {
                        if (Chiaki.session)
                            Chiaki.window.close();
                        else
                            streamMenuWindow.mainViewRequested();
                    }
                    KeyNavigation.right: volumeSlider
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                    contentItem: Text {
                        text: closeButton.text
                        color: closeButton.down ? Theme.danger : Theme.text
                        font.pixelSize: 26
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: 12
                        color: closeButton.down ? "#2A1416" : (closeButton.hovered ? Theme.surfaceHover : "transparent")
                        border.width: 1
                        border.color: closeButton.down ? Theme.danger : "transparent"
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 36
                    color: Theme.border
                }

                ColumnLayout {
                    spacing: 0
                    Slider {
                        id: volumeSlider
                        Layout.preferredWidth: 120
                        orientation: Qt.Horizontal
                        from: 0
                        to: 128
                        stepSize: 1
                        padding: 8
                        value: Chiaki.settings.audioVolume
                        onMoved: Chiaki.settings.audioVolume = value
                        KeyNavigation.left: closeButton
                        KeyNavigation.right: muteButton
                        Keys.onEscapePressed: streamMenuWindow.closeRequested()
                    }
                    Label {
                        text: ((volumeSlider.value / 128.0) * 100).toFixed(0) + qsTr("% volume")
                        color: Theme.textFaint
                        font.pixelSize: Theme.tiny
                        Layout.alignment: Qt.AlignHCenter
                    }
                }

                MenuButton {
                    id: muteButton
                    text: qsTr("Mic")
                    checkable: true
                    enabled: Chiaki.session && Chiaki.session.connected
                    checked: Chiaki.session && !Chiaki.session.muted
                    onToggled: Chiaki.session.muted = !Chiaki.session.muted
                    KeyNavigation.left: volumeSlider
                    KeyNavigation.right: zoomButton
                    Keys.onReturnPressed: toggled()
                }

                MenuButton {
                    id: zoomButton
                    text: qsTr("Zoom")
                    checkable: true
                    checked: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom
                    onToggled: Chiaki.window.videoMode = Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Zoom
                    KeyNavigation.left: muteButton
                    KeyNavigation.right: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? zoomFactor : stretchButton
                    Keys.onReturnPressed: toggled()
                }

                Slider {
                    id: zoomFactor
                    orientation: Qt.Horizontal
                    Layout.preferredWidth: 90
                    from: -1
                    to: 4
                    stepSize: 0.01
                    visible: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom
                    value: Chiaki.window.ZoomFactor
                    onMoved: {
                        Chiaki.window.ZoomFactor = value
                        Chiaki.settings.sZoomFactor = value
                    }
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                }

                MenuButton {
                    id: stretchButton
                    text: qsTr("Stretch")
                    checkable: true
                    checked: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Stretch
                    onToggled: Chiaki.window.videoMode = Chiaki.window.videoMode == ChiakiWindow.VideoMode.Stretch ? ChiakiWindow.VideoMode.Normal : ChiakiWindow.VideoMode.Stretch
                    KeyNavigation.left: Chiaki.window.videoMode == ChiakiWindow.VideoMode.Zoom ? zoomFactor : zoomButton
                    KeyNavigation.right: defaultButton
                    Keys.onReturnPressed: toggled()
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 36
                    color: Theme.border
                }

                // presets video
                RowLayout {
                    spacing: 4

                    MenuButton {
                        id: defaultButton
                        text: qsTr("Default")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Default
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Default
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.Default
                        }
                        KeyNavigation.left: stretchButton
                        KeyNavigation.right: highQualityButton
                        Keys.onReturnPressed: toggled()
                    }

                    MenuButton {
                        id: highQualityButton
                        text: qsTr("Quality")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQuality
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQuality
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.HighQuality
                        }
                        KeyNavigation.left: defaultButton
                        KeyNavigation.right: highQualitySpatialButton
                        Keys.onReturnPressed: toggled()
                    }

                    MenuButton {
                        id: highQualitySpatialButton
                        text: qsTr("Quality +")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQualitySpatial
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial
                        }
                        KeyNavigation.left: highQualityButton
                        KeyNavigation.right: highQualityAdvancedSpatialButton
                        Keys.onReturnPressed: toggled()
                    }

                    MenuButton {
                        id: highQualityAdvancedSpatialButton
                        text: qsTr("Quality ++")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial
                        }
                        KeyNavigation.left: highQualitySpatialButton
                        KeyNavigation.right: customButton
                        Keys.onReturnPressed: toggled()
                    }

                    MenuButton {
                        id: customButton
                        text: qsTr("Custom")
                        checkable: true
                        checked: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                        onToggled: {
                            Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom
                            Chiaki.settings.videoPreset = ChiakiWindow.VideoPreset.Custom
                        }
                        KeyNavigation.left: highQualityAdvancedSpatialButton
                        KeyNavigation.right: displaySettingsButton
                        Keys.onReturnPressed: toggled()
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 36
                    color: Theme.border
                }

                ToolButton {
                    id: displaySettingsButton
                    text: qsTr("Display")
                    padding: 12
                    icon.source: "qrc:/icons/settings-20px.svg"
                    icon.width: 18
                    icon.height: 18
                    activeFocusOnTab: true
                    onClicked: streamMenuWindow.displaySettingsRequested()
                    KeyNavigation.left: customButton
                    KeyNavigation.right: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom ? placeboSettingsButton : displaySettingsButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                    contentItem: RowLayout {
                        spacing: 8
                        Image {
                            source: "qrc:/icons/settings-20px.svg"
                            sourceSize: Qt.size(18, 18)
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                        }
                        Text {
                            text: displaySettingsButton.text
                            color: Theme.textMuted
                            font.pixelSize: 13
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    background: Rectangle {
                        radius: Theme.radiusSmall
                        color: displaySettingsButton.activeFocus ? Theme.surfaceHover : "transparent"
                        border.width: 1
                        border.color: displaySettingsButton.activeFocus ? Theme.borderStrong : "transparent"
                    }
                }

                ToolButton {
                    id: placeboSettingsButton
                    text: qsTr("Placebo")
                    padding: 12
                    icon.source: "qrc:/icons/settings-20px.svg"
                    icon.width: 18
                    icon.height: 18
                    visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                    activeFocusOnTab: true
                    onClicked: streamMenuWindow.placeboSettingsRequested()
                    KeyNavigation.left: displaySettingsButton
                    Keys.onReturnPressed: clicked()
                    Keys.onEscapePressed: streamMenuWindow.closeRequested()
                    contentItem: Text {
                        text: placeboSettingsButton.text
                        color: Theme.textMuted
                        font.pixelSize: 13
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: Theme.radiusSmall
                        color: placeboSettingsButton.activeFocus ? Theme.surfaceHover : "transparent"
                        border.width: 1
                        border.color: placeboSettingsButton.activeFocus ? Theme.borderStrong : "transparent"
                    }
                }
            }
        }
    }
}
