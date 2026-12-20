import QtCore
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Dialogs

import org.streetpea.chiaking

import "controls" as C

DialogView {
    enum Console {
        PS4,
        PS5
    }
    property int selectedConsole: SettingsDialog.Console.PS5
    property bool quitControllerMapping: true
    property bool showAboutOnOpen: false
    onVisibleChanged: if(visible && showAboutOnOpen) { showAboutOnOpen = false; aboutDialog.open() }
    id: dialog
    title: qsTr("Settings")
    buttonVisible: false

    // ---------------------------------------------------------------- helpers
    function flickContainsItem(flick, item) {
        let current = item;
        while (current) {
            if (current === flick || current === flick.contentItem)
                return true;
            current = current.parent;
        }
        return false;
    }
    function flickVisibilityTarget(flick, item) {
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.parent === flick.contentItem)
                return current;
            if (current.parent && current.parent.parent === flick.contentItem)
                return current;
            current = current.parent;
        }
        return item;
    }
    function ensureItemVisibleInFlick(flick, item) {
        if (!flick || !item || !flickContainsItem(flick, item))
            return;
        const target = flickVisibilityTarget(flick, item);
        const top = target.mapToItem(flick.contentItem, 0, 0).y;
        const bottom = top + target.height;
        if (top < flick.contentY)
            flick.contentY = top;
        else if (bottom > flick.contentY + flick.height)
            flick.contentY = bottom - flick.height;
    }
    function itemIsInsideNestedScrollable(flick, item) {
        let current = item ? item.parent : null;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return true;
            current = current.parent;
        }
        return false;
    }
    function nestedScrollableTarget(flick, item) {
        let current = item;
        while (current && current !== flick && current !== flick.contentItem) {
            if (current.contentY !== undefined && current.contentHeight !== undefined && current !== flick)
                return current;
            current = current.parent;
        }
        return item;
    }
    function ensureActiveFocusVisible() {
        const flick = activeSettingsFlick();
        const window = dialog.Window.window;
        if (!flick || !window || !window.activeFocusItem)
            return;
        const target = itemIsInsideNestedScrollable(flick, window.activeFocusItem)
            ? nestedScrollableTarget(flick, window.activeFocusItem)
            : window.activeFocusItem;
        ensureItemVisibleInFlick(flick, target);
    }
    function scrollFlickKeepingItemVisible(flick, item, delta) {
        if (!flick || !item)
            return;
        const maxContentY = Math.max(0, flick.contentHeight - flick.height);
        if (maxContentY <= 0)
            return;
        flick.contentY = Math.max(0, Math.min(maxContentY, flick.contentY + delta));
    }
    function focusCurrentTabFirstItem() {
        let item = null;
        switch (bar.currentIndex) {
        case 0: item = disconnectAction; break;
        case 1: item = hwDecoderCombo; break;
        case 2: item = latencyPresetCombo; break;
        case 3: item = audioOutDevice; break;
        case 4: item = registerNewButton; break;
        case 5: item = resetAllKeys; break;
        case 6: item = controllerMappingChange; break;
        case 7: item = firstRemoteFocusableItem(); break;
        case 8: item = profile; break;
        }
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }
    function activeSettingsFlick() {
        switch (bar.currentIndex) {
        case 0: return generalFlick;
        case 1: return videoFlick;
        case 2: return streamFlick;
        case 3: return audiowifiFlick;
        case 4: return consolesFlick;
        case 5: return keysFlick;
        case 6: return controllersFlick;
        case 7: return remoteFlick;
        case 8: return configFlick;
        default: return null;
        }
    }

    function firstRemoteFocusableItem() {
        if (openPsnLogin.visible)
            return openPsnLogin;
        if (resetPsnTokens.visible)
            return resetPsnTokens;
        if (holePunchGuessingCheckbox.visible)
            return holePunchGuessingCheckbox;
        if (portGuessCountSlider.visible)
            return portGuessCountSlider;
        if (portGuessSocketSlider.visible)
            return portGuessSocketSlider;
        return remoteFlick;
    }
    Keys.onPressed: (event) => {
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_PageUp:
            bar.decrementCurrentIndex();
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            bar.incrementCurrentIndex();
            event.accepted = true;
            break;
        case Qt.Key_Up:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY <= 0.001)
                return;
            flick.flick(0, 500);
            event.accepted = true;
            break;
        }
        case Qt.Key_Down:
        {
            const flick = activeSettingsFlick();
            if (!flick || flick.contentHeight <= flick.height || flick.contentY >= flick.contentHeight - flick.height - 0.001)
                return;
            flick.flick(0, -500);
            event.accepted = true;
            break;
        }
        }
    }

    // ---------------------------------------------------------------- composants
    // Carte de réglages (fond, bordure, titre de section).
    component SettingsCard: Rectangle {
        id: card
        property string title: ""
        default property alias content: cardBody.data
        Layout.fillWidth: true
        implicitHeight: cardColumn.implicitHeight + 34
        radius: Theme.radius
        color: Theme.surface
        border.width: 1
        border.color: Theme.border

        ColumnLayout {
            id: cardColumn
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 17
            }
            spacing: 2

            RowLayout {
                visible: card.title.length > 0
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                spacing: 8
                Rectangle {
                    Layout.preferredWidth: 3
                    Layout.preferredHeight: 15
                    radius: 2
                    color: Theme.accent
                }
                Label {
                    text: card.title
                    color: Theme.text
                    font.pixelSize: Theme.body + 1
                    font.weight: Font.DemiBold
                }
            }

            ColumnLayout {
                id: cardBody
                Layout.fillWidth: true
                spacing: 0
            }
        }
    }

    // Ligne de réglage : libellé (+ description / défaut) à gauche, contrôle à droite.
    component SettingsRow: ColumnLayout {
        id: row
        property string label: ""
        property string hint: ""
        property bool showDivider: true
        default property alias control: slot.data
        Layout.fillWidth: true
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 10
            Layout.bottomMargin: 10
            spacing: 24

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 3
                Label {
                    Layout.fillWidth: true
                    text: row.label
                    color: Theme.text
                    font.pixelSize: Theme.body
                    wrapMode: Text.Wrap
                }
                Label {
                    Layout.fillWidth: true
                    visible: row.hint.length > 0
                    text: row.hint
                    color: Theme.textFaint
                    font.pixelSize: Theme.tiny
                    wrapMode: Text.Wrap
                }
            }

            RowLayout {
                id: slot
                Layout.alignment: Qt.AlignVCenter
                spacing: 10
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: Theme.border
            opacity: 0.65
            visible: row.showDivider
        }
    }

    // Onglet de la barre supérieure (pastille).
    component SettingsTab: TabButton {
        id: tab
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        implicitHeight: 44
        implicitWidth: tabLabel.implicitWidth + leftPadding + rightPadding
        // Largeur explicite : sinon TabBar répartit la largeur également entre les onglets.
        width: implicitWidth
        leftPadding: 22
        rightPadding: 22
        font.pixelSize: 15
        font.weight: Font.DemiBold

        contentItem: Text {
            id: tabLabel
            text: tab.text
            font: tab.font
            color: tab.checked ? "#FFFFFF" : (tab.hovered ? Theme.text : Theme.textMuted)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 18
            color: tab.checked ? Theme.accent : (tab.hovered ? Theme.surfaceHover : "transparent")
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    // Barre de défilement verticale discrète mais toujours visible quand la page déborde.
    component SettingsScrollBar: ScrollBar {
        id: sb
        policy: ScrollBar.AlwaysOn
        width: 12
        padding: 2
        contentItem: Rectangle {
            implicitWidth: 6
            implicitHeight: 100
            radius: 3
            color: sb.pressed ? Theme.accent : (sb.hovered ? Theme.borderStrong : "#34465C")
            opacity: sb.active || sb.hovered ? 1.0 : 0.8
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        background: Item { }
    }

    // Défilement à la molette / au trackpad sur toute la page, même au-dessus d'un contrôle.
    component SettingsWheel: WheelHandler {
        id: wheel
        property Flickable flick
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: (event) => {
            if (!flick)
                return;
            const delta = event.pixelDelta.y !== 0 ? event.pixelDelta.y * 0.8 : event.angleDelta.y * 0.65;
            if (delta === 0)
                return;
            const maxY = Math.max(0, flick.contentHeight - flick.height);
            flick.contentY = Math.max(0, Math.min(maxY, flick.contentY - delta));
            event.accepted = true;
        }
    }

    // ---------------------------------------------------------------- contenu
    Item {
        anchors.fill: parent

        TabBar {
            id: bar
            anchors {
                top: parent.top
                horizontalCenter: parent.horizontalCenter
                topMargin: 6
            }
            spacing: 4
            padding: 6
            contentItem: ListView {
                model: bar.contentModel
                currentIndex: bar.currentIndex
                spacing: bar.spacing
                orientation: ListView.Horizontal
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.AutoFlickIfNeeded
                snapMode: ListView.SnapToItem
            }
            background: Rectangle {
                radius: height / 2
                color: Theme.surface
                border.width: 1
                border.color: Theme.border
            }

            SettingsTab { id: general; text: qsTr("General") }
            SettingsTab { id: video; text: qsTr("Video") }
            SettingsTab { id: stream; text: qsTr("Stream") }
            SettingsTab { id: audio; text: qsTr("Audio/Wifi") }
            SettingsTab { id: consoles; text: qsTr("Consoles") }
            SettingsTab { id: keys; text: qsTr("Keys") }
            SettingsTab { id: controllers; text: qsTr("Controllers") }
            SettingsTab { id: remote; text: qsTr("Remote") }
            SettingsTab { id: config; text: qsTr("Config") }
        }

        StackLayout {
            anchors {
                top: bar.bottom
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                topMargin: 6
            }
            currentIndex: bar.currentIndex
            onCurrentIndexChanged: {
                dialog.focusCurrentTabFirstItem()
                Qt.callLater(dialog.ensureActiveFocusVisible)
            }

            // ============================================================ General
            Item {
                Flickable {
                    id: generalFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: generalLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: generalFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: generalFlick.contentHeight > generalFlick.height
                    }
                    ColumnLayout {
                        id: generalLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        SettingsCard {
                            title: qsTr("Interface")

                            SettingsRow {
                                label: qsTr("Language:")
                                C.ReplayComboBox {
                                    id: languageBox
                                    Layout.preferredWidth: 320
                                    property var languageCodes: Chiaki.window.availableLanguageCodes()
                                    model: languageCodes.map(function(c) { return Chiaki.window.languageDisplayName(c) })
                                    currentIndex: Math.max(0, languageCodes.indexOf(Chiaki.window.language))
                                    onActivated: index => Chiaki.window.setLanguage(languageCodes[index])
                                }
                            }

                            SettingsRow {
                                label: qsTr("Audio/Video:")
                                hint: qsTr("Default: %1").arg(qsTr("Audio and Video Enabled"))
                                C.ReplayComboBox {
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Audio and Video Enabled"), qsTr("Audio Disabled"), qsTr("Video Disabled"), qsTr("Audio and Video Disabled")]
                                    currentIndex: Chiaki.settings.audioVideoDisabled
                                    onActivated: index => Chiaki.settings.audioVideoDisabled = index
                                }
                            }

                            SettingsRow {
                                label: qsTr("Streamer Mode (Hides Info)")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                C.ReplaySwitch {
                                    id: streamerMode
                                    checked: Chiaki.settings.streamerMode
                                    onToggled: Chiaki.settings.streamerMode = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Stream Menu Shortcut Enabled")
                                hint: qsTr("Default: %1").arg(qsTr("On"))
                                showDivider: !Chiaki.settings.streamMenuEnabled
                                C.ReplaySwitch {
                                    id: streamMenu
                                    checked: Chiaki.settings.streamMenuEnabled
                                    onToggled: Chiaki.settings.streamMenuEnabled = checked
                                    KeyNavigation.priority: KeyNavigation.BeforeItem
                                    KeyNavigation.up: streamerMode
                                    KeyNavigation.left: streamMenu
                                    KeyNavigation.right: streamMenu
                                    KeyNavigation.down: {
                                        if (streamMenuShortcut1.visible)
                                            streamMenuShortcut1
                                        else
                                            streamMenu
                                    }
                                }
                            }

                            ColumnLayout {
                                visible: Chiaki.settings.streamMenuEnabled
                                Layout.fillWidth: true
                                Layout.topMargin: 2
                                Layout.bottomMargin: 10
                                spacing: 7

                                Label {
                                    text: qsTr("Stream Menu Combo:")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    Layout.leftMargin: 2
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    C.ReplayComboBox {
                                        id: streamMenuShortcut1
                                        visible: Chiaki.settings.streamMenuEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.streamMenuShortcut1
                                        onActivated: index => Chiaki.settings.streamMenuShortcut1 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: streamMenu
                                        KeyNavigation.down: streamMenuShortcut1
                                        KeyNavigation.left: streamMenuShortcut1
                                        KeyNavigation.right: streamMenuShortcut2
                                    }
                                    C.ReplayComboBox {
                                        id: streamMenuShortcut2
                                        visible: Chiaki.settings.streamMenuEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.streamMenuShortcut2
                                        onActivated: index => Chiaki.settings.streamMenuShortcut2 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: streamMenu
                                        KeyNavigation.down: streamMenuShortcut2
                                        KeyNavigation.left: streamMenuShortcut1
                                        KeyNavigation.right: streamMenuShortcut3
                                    }
                                    C.ReplayComboBox {
                                        id: streamMenuShortcut3
                                        visible: Chiaki.settings.streamMenuEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.streamMenuShortcut3
                                        onActivated: index => Chiaki.settings.streamMenuShortcut3 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: streamMenu
                                        KeyNavigation.down: streamMenuShortcut3
                                        KeyNavigation.left: streamMenuShortcut2
                                        KeyNavigation.right: streamMenuShortcut4
                                    }
                                    C.ReplayComboBox {
                                        id: streamMenuShortcut4
                                        visible: Chiaki.settings.streamMenuEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.streamMenuShortcut4
                                        onActivated: index => Chiaki.settings.streamMenuShortcut4 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: streamMenu
                                        KeyNavigation.down: streamMenuShortcut4
                                        KeyNavigation.left: streamMenuShortcut3
                                        KeyNavigation.right: streamMenuShortcut4
                                    }
                                }
                                Label {
                                    text: qsTr("Default: %1").arg("L1 + R1 + L3 + R3")
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.tiny
                                    Layout.leftMargin: 2
                                }
                            }

                            SettingsRow {
                                label: qsTr("Log Directory:")
                                hint: Chiaki.settings.logDirectory
                                showDivider: false
                                C.ReplayButton {
                                    id: openButton
                                    text: qsTr("Open")
                                    onClicked: Qt.openUrlExternally("file://" + Chiaki.settings.logDirectory)
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Console behavior")

                            SettingsRow {
                                label: qsTr("Action On Disconnect:")
                                hint: qsTr("Default: %1").arg(qsTr("Ask"))
                                C.ReplayComboBox {
                                    id: disconnectAction
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Do Nothing"), qsTr("Enter Sleep Mode"), qsTr("Ask")]
                                    currentIndex: Chiaki.settings.disconnectAction
                                    onActivated: index => Chiaki.settings.disconnectAction = index
                                }
                            }

                            SettingsRow {
                                label: qsTr("Action On Suspend:")
                                hint: qsTr("Default: %1").arg(qsTr("Do Nothing"))
                                showDivider: false
                                C.ReplayComboBox {
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Do Nothing"), qsTr("Enter Sleep Mode")]
                                    currentIndex: Chiaki.settings.suspendAction
                                    onActivated: index => Chiaki.settings.suspendAction = index
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Steam Deck")
                            visible: typeof Chiaki.settings.steamDeckHaptics !== "undefined" || typeof Chiaki.settings.verticalDeck !== "undefined"

                            SettingsRow {
                                label: qsTr("Steam Deck Haptics:")
                                hint: qsTr("True haptics for SteamDeck, better quality but noisier") + "  ·  " + qsTr("Default: %1").arg(qsTr("Off"))
                                visible: (typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                                C.ReplaySwitch {
                                    checked: {
                                        if(typeof Chiaki.settings.steamDeckHaptics !== "undefined")
                                            Chiaki.settings.steamDeckHaptics
                                        else
                                            false
                                    }
                                    onToggled: Chiaki.settings.steamDeckHaptics = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Steam Deck Vertical:")
                                hint: qsTr("Use Steam Deck in vertical orientation (motion controls)") + "  ·  " + qsTr("Default: %1").arg(qsTr("Off"))
                                visible: typeof Chiaki.settings.verticalDeck !== "undefined"
                                showDivider: false
                                C.ReplaySwitch {
                                    checked: {
                                        if(typeof Chiaki.settings.verticalDeck !== "undefined")
                                            Chiaki.settings.verticalDeck
                                        else
                                            false
                                    }
                                    onToggled: Chiaki.settings.verticalDeck = checked
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================ Video
            Item {
                Flickable {
                    id: videoFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: videoLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: videoFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: videoFlick.contentHeight > videoFlick.height
                    }
                    ColumnLayout {
                        id: videoLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        SettingsCard {
                            title: qsTr("Display")

                            SettingsRow {
                                label: qsTr("Hardware Decoder:")
                                hint: qsTr("Default: %1").arg(qsTr("Auto"))
                                C.ReplayComboBox {
                                    id: hwDecoderCombo
                                    Layout.preferredWidth: 320
                                    model: Chiaki.settings.availableDecoders
                                    currentIndex: Math.max(0, model.indexOf(Chiaki.settings.decoder))
                                    KeyNavigation.priority: KeyNavigation.BeforeItem
                                    KeyNavigation.up: hwDecoderCombo
                                    KeyNavigation.right: zeroCopyCheck
                                    KeyNavigation.down: windowTypeCombo
                                    onActivated: (index) => Chiaki.settings.decoder = index ? model[index] : ""
                                }
                            }

                            SettingsRow {
                                label: qsTr("Zero-Copy")
                                C.ReplaySwitch {
                                    id: zeroCopyCheck
                                    KeyNavigation.priority: KeyNavigation.BeforeItem
                                    KeyNavigation.up: zeroCopyCheck
                                    KeyNavigation.left: hwDecoderCombo
                                    KeyNavigation.down: windowTypeCombo
                                    checked: Chiaki.settings.useZeroCopy
                                    onToggled: Chiaki.settings.useZeroCopy = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Window Type:")
                                hint: qsTr("Default: %1").arg(qsTr("Fullscreen"))
                                C.ReplayComboBox {
                                    id: windowTypeCombo
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Stream Resolution"), qsTr("Custom Resolution"), qsTr("Adjust Resolution Manually"), qsTr("Fullscreen"), qsTr("Zoom [adjust zoom using slider in stream menu]"), qsTr("Stretch")]
                                    currentIndex: Chiaki.settings.windowType
                                    onActivated: (index) => Chiaki.settings.windowType = index;
                                }
                            }

                            SettingsRow {
                                visible: Chiaki.settings.windowType == 1
                                label: qsTr("Custom Resolution Width")
                                hint: qsTr("Default: %1").arg("1920")
                                C.ReplayTextField {
                                    id: customResolutionWidth
                                    Layout.preferredWidth: 150
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.customResolutionWidth
                                    error: text.length > 0 && !validate()
                                    onEditingFinished: {
                                        if (validate()) {
                                            Chiaki.settings.customResolutionWidth = parseInt(text);
                                        } else {
                                            Chiaki.settings.customResolutionWidth = 0;
                                            text = "";
                                        }
                                    }
                                    function validate() {
                                        var num = parseInt(text);
                                        return num >= 0 && num <= 9999;
                                    }
                                }
                                Label {
                                    text: "px"
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                }
                            }

                            SettingsRow {
                                visible: Chiaki.settings.windowType == 1
                                label: qsTr("Custom Resolution Height")
                                hint: qsTr("Default: %1").arg("1080")
                                C.ReplayTextField {
                                    id: customResolutionHeight
                                    Layout.preferredWidth: 150
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.customResolutionHeight
                                    error: text.length > 0 && !validate()
                                    onEditingFinished: {
                                        if (validate()) {
                                            Chiaki.settings.customResolutionHeight = parseInt(text);
                                        } else {
                                            Chiaki.settings.customResolutionHeight = 0;
                                            text = "";
                                        }
                                    }
                                    function validate() {
                                        var num = parseInt(text);
                                        return num >= 0 && num <= 9999;
                                    }
                                }
                                Label {
                                    text: "px"
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                }
                            }

                            SettingsRow {
                                label: qsTr("Toggle Fullscreen on Double-click:")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.fullscreenDoubleClick
                                    onToggled: Chiaki.settings.fullscreenDoubleClick = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Hide Cursor during Stream")
                                hint: qsTr("Default: %1").arg(qsTr("On"))
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.hideCursor
                                    onToggled: Chiaki.settings.hideCursor = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Vertical Sync:")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                showDivider: false
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.vSyncEnabled
                                    onToggled: {
                                        Chiaki.settings.vSyncEnabled = checked
                                        if (Chiaki.window.runtimeRendererBackend === 1 && Chiaki.settings.restartApplication())
                                            Qt.quit()
                                    }
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Rendering")

                            SettingsRow {
                                label: qsTr("Render Preset:")
                                hint: qsTr("Default: %1").arg(qsTr("High Quality"))
                                C.ReplayComboBox {
                                    Layout.preferredWidth: 380
                                    model: [qsTr("Fast"), qsTr("Default"), qsTr("High Quality"), qsTr("High Quality + Spatial Upscaling"), qsTr("High Quality + Advanced Spatial Upscaling"), qsTr("Custom")]
                                    currentIndex: Chiaki.settings.videoPreset
                                    onActivated: (index) => {
                                        Chiaki.settings.videoPreset = index;
                                        switch (index) {
                                        case 0: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Fast; break;
                                        case 1: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Default; break;
                                        case 2: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQuality; break;
                                        case 3: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualitySpatial; break;
                                        case 4: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.HighQualityAdvancedSpatial; break;
                                        case 5: Chiaki.window.videoPreset = ChiakiWindow.VideoPreset.Custom; break;
                                        }
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Frame Delivery:")
                                hint: qsTr("Default: %1").arg(qsTr("Direct Mapping"))
                                C.ReplayComboBox {
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Direct Mapping"), qsTr("Frame Queue")]
                                    currentIndex: Chiaki.settings.directFrameMapping ? 0 : 1
                                    onActivated: (index) => {
                                        const direct = index === 0;
                                        if (direct === Chiaki.settings.directFrameMapping)
                                            return;
                                        Chiaki.settings.directFrameMapping = direct;
                                        if (Chiaki.settings.restartApplication())
                                            Qt.quit();
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Frame Mixer:")
                                hint: qsTr("Default: %1").arg(qsTr("None"))
                                C.ReplayComboBox {
                                    Layout.preferredWidth: 320
                                    enabled: !Chiaki.settings.directFrameMapping
                                    model: [qsTr("None"), qsTr("Oversample"), qsTr("Hermite"), qsTr("Linear"), qsTr("Cubic")]
                                    currentIndex: Chiaki.settings.directFrameMapping ? 0 : Chiaki.settings.placeboFrameMixer
                                    onActivated: index => Chiaki.settings.placeboFrameMixer = index
                                }
                            }

                            SettingsRow {
                                label: qsTr("Renderer Backend:")
                                hint: qsTr("Default: %1").arg(qsTr("Vulkan"))
                                C.ReplayComboBox {
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Vulkan"), qsTr("OpenGL")]
                                    currentIndex: Chiaki.settings.rendererBackend
                                    onActivated: (index) => {
                                        if (index === Chiaki.settings.rendererBackend)
                                            return;
                                        Chiaki.settings.rendererBackend = index;
                                        if (Chiaki.settings.restartApplication())
                                            Qt.quit();
                                    }
                                }
                            }

                            SettingsRow {
                                visible: Chiaki.settings.rendererBackend == 0
                                label: qsTr("Vulkan Deferred Swap:")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                showDivider: false
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.vulkanDeferredSwap
                                    onToggled: Chiaki.settings.vulkanDeferredSwap = checked
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Advanced")

                            SettingsRow {
                                visible: Chiaki.window.videoPreset == ChiakiWindow.VideoPreset.Custom
                                label: qsTr("Custom Renderer Settings")
                                C.ReplayButton {
                                    id: customRendererSettings
                                    text: qsTr("Open")
                                    onClicked: root.showPlaceboSettingsDialog()
                                }
                            }

                            SettingsRow {
                                label: qsTr("Display Settings")
                                showDivider: false
                                C.ReplayButton {
                                    id: displaySettings
                                    text: qsTr("Open")
                                    lastInFocusChain: true
                                    onClicked: root.showDisplaySettingsDialog()
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================ Stream
            Item {
                Flickable {
                    id: streamFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: streamLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: streamFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: streamFlick.contentHeight > streamFlick.height
                    }
                    ColumnLayout {
                        id: streamLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        SettingsCard {
                            title: qsTr("Latency")

                            SettingsRow {
                                label: qsTr("Latency Preset:")
                                hint: qsTr("Applies a bundle of settings optimized for low input-to-display latency. Switch back to Custom to tune everything by hand.")
                                showDivider: false
                                C.ReplayComboBox {
                                    id: latencyPresetCombo
                                    property bool applyingPreset: false
                                    Layout.preferredWidth: 320
                                    firstInFocusChain: true
                                    model: [qsTr("Custom (manual)"), qsTr("Balanced (defaults)"), qsTr("Low Latency"), qsTr("Ultra Low Latency")]
                                    currentIndex: Chiaki.settings.latencyPreset
                                    // Any manual edit of a preset-managed setting persists the switch
                                    // back to Custom, so reopening Settings shows the real state.
                                    function markCustom() {
                                        if (!applyingPreset && !Chiaki.settings.bulkRefreshActive && Chiaki.settings.latencyPreset !== 0)
                                            Chiaki.settings.latencyPreset = 0
                                    }
                                    onActivated: (index) => {
                                        applyingPreset = true
                                        Chiaki.settings.applyLatencyPreset(index)
                                        applyingPreset = false
                                    }
                                    Connections {
                                        target: Chiaki.settings
                                        function onResolutionLocalPS4Changed() { latencyPresetCombo.markCustom() }
                                        function onResolutionRemotePS4Changed() { latencyPresetCombo.markCustom() }
                                        function onResolutionLocalPS5Changed() { latencyPresetCombo.markCustom() }
                                        function onResolutionRemotePS5Changed() { latencyPresetCombo.markCustom() }
                                        function onFpsLocalPS4Changed() { latencyPresetCombo.markCustom() }
                                        function onFpsRemotePS4Changed() { latencyPresetCombo.markCustom() }
                                        function onFpsLocalPS5Changed() { latencyPresetCombo.markCustom() }
                                        function onFpsRemotePS5Changed() { latencyPresetCombo.markCustom() }
                                        function onBitrateLocalPS4Changed() { latencyPresetCombo.markCustom() }
                                        function onBitrateRemotePS4Changed() { latencyPresetCombo.markCustom() }
                                        function onBitrateLocalPS5Changed() { latencyPresetCombo.markCustom() }
                                        function onBitrateRemotePS5Changed() { latencyPresetCombo.markCustom() }
                                        function onCodecLocalPS5Changed() { latencyPresetCombo.markCustom() }
                                        function onCodecRemotePS5Changed() { latencyPresetCombo.markCustom() }
                                        function onVSyncEnabledChanged() { latencyPresetCombo.markCustom() }
                                        function onIDROnFECFailureEnabledChanged() { latencyPresetCombo.markCustom() }
                                        function onPlaceboFrameMixerChanged() { latencyPresetCombo.markCustom() }
                                        function onDirectFrameMappingChanged() { latencyPresetCombo.markCustom() }
                                        function onPlaceboDeinterlaceEnabledChanged() { latencyPresetCombo.markCustom() }
                                        function onPlaceboDebandEnabledChanged() { latencyPresetCombo.markCustom() }
                                        function onUseZeroCopyChanged() { latencyPresetCombo.markCustom() }
                                        function onVulkanDeferredSwapChanged() { latencyPresetCombo.markCustom() }
                                        function onVideoPresetChanged() { latencyPresetCombo.markCustom() }
                                        function onAudioBufferSizeChanged() { latencyPresetCombo.markCustom() }
                                        function onAudioJitterPrefillChanged() { latencyPresetCombo.markCustom() }
                                        function onAudioJitterBufferSizeChanged() { latencyPresetCombo.markCustom() }
                                        function onAvReorderTimeoutUsChanged() { latencyPresetCombo.markCustom() }
                                        function onIdrRetryIntervalMsChanged() { latencyPresetCombo.markCustom() }
                                        function onCongestionControlIntervalMsChanged() { latencyPresetCombo.markCustom() }
                                        function onInputPollIntervalMsChanged() { latencyPresetCombo.markCustom() }
                                        function onPacketLossReportedMaxChanged() { latencyPresetCombo.markCustom() }
                                        function onDecoderChanged() { latencyPresetCombo.markCustom() }
                                    }
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Stream quality")

                            GridLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 4
                                Layout.bottomMargin: 6
                                columns: 3
                                columnSpacing: 12
                                rowSpacing: 11

                                Label {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 200
                                    text: qsTr("Settings for:")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    verticalAlignment: Text.AlignVCenter
                                }
                                C.ReplayComboBox {
                                    id: consoleSelection
                                    Layout.fillWidth: true
                                    Layout.columnSpan: 2
                                    Layout.preferredWidth: 300
                                    model: [qsTr("PS4"), qsTr("PS5")]
                                    currentIndex: selectedConsole
                                    onActivated: (index) => selectedConsole = index
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                    KeyNavigation.down: {
                                        if(selectedConsole == SettingsDialog.Console.PS4)
                                            resolutionLocalPS4
                                        else
                                            resolutionLocalPS5
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 200
                                    Layout.preferredHeight: 1
                                }
                                Label {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    text: qsTr("Local")
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.tiny
                                    font.weight: Font.DemiBold
                                }
                                Label {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    text: qsTr("Remote")
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.tiny
                                    font.weight: Font.DemiBold
                                }

                                Label {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 200
                                    text: qsTr("Resolution:")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    verticalAlignment: Text.AlignVCenter
                                }
                                C.ReplayComboBox {
                                    id: resolutionLocalPS4
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                                    currentIndex: Chiaki.settings.resolutionLocalPS4 - 1
                                    onActivated: (index) => {
                                        Chiaki.settings.resolutionLocalPS4 = index + 1
                                        Chiaki.settings.bitrateLocalPS4 = 0
                                    }
                                    visible: selectedConsole == SettingsDialog.Console.PS4
                                    KeyNavigation.right: resolutionRemotePS4
                                    KeyNavigation.down: fpsLocalPS4
                                    KeyNavigation.up: consoleSelection
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                                C.ReplayComboBox {
                                    id: resolutionRemotePS4
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p (PS5 and PS4 Pro)")]
                                    currentIndex: Chiaki.settings.resolutionRemotePS4 - 1
                                    onActivated: (index) => {
                                        Chiaki.settings.resolutionRemotePS4 = index + 1
                                        Chiaki.settings.bitrateRemotePS4 = 0
                                    }
                                    visible: selectedConsole == SettingsDialog.Console.PS4
                                    KeyNavigation.left: resolutionLocalPS4
                                    KeyNavigation.down: fpsRemotePS4
                                    KeyNavigation.up: consoleSelection
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                                C.ReplayComboBox {
                                    id: resolutionLocalPS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("360p"), qsTr("540p"), qsTr("720p"), qsTr("1080p (Default)")]
                                    currentIndex: Chiaki.settings.resolutionLocalPS5 - 1
                                    onActivated: (index) => {
                                        Chiaki.settings.resolutionLocalPS5 = index + 1
                                        Chiaki.settings.bitrateLocalPS5 = 0
                                    }
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    KeyNavigation.right: resolutionRemotePS5
                                    KeyNavigation.up: consoleSelection
                                    KeyNavigation.down: fpsLocalPS5
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                                C.ReplayComboBox {
                                    id: resolutionRemotePS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("360p"), qsTr("540p"), qsTr("720p (Default)"), qsTr("1080p")]
                                    currentIndex: Chiaki.settings.resolutionRemotePS5 - 1
                                    onActivated: (index) => {
                                        Chiaki.settings.resolutionRemotePS5 = index + 1
                                        Chiaki.settings.bitrateRemotePS5 = 0
                                    }
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    KeyNavigation.left: resolutionLocalPS5
                                    KeyNavigation.up: consoleSelection
                                    KeyNavigation.down: fpsRemotePS5
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }

                                Label {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 200
                                    text: qsTr("FPS:")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    verticalAlignment: Text.AlignVCenter
                                }
                                C.ReplayComboBox {
                                    id: fpsLocalPS4
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                                    currentIndex: (Chiaki.settings.fpsLocalPS4 / 30) - 1
                                    onActivated: (index) => Chiaki.settings.fpsLocalPS4 = (index + 1) * 30
                                    visible: selectedConsole == SettingsDialog.Console.PS4
                                    KeyNavigation.up: resolutionLocalPS4
                                    KeyNavigation.right: fpsRemotePS4
                                    KeyNavigation.down: bitrateLocalPS4
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                                C.ReplayComboBox {
                                    id: fpsRemotePS4
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                                    currentIndex: (Chiaki.settings.fpsRemotePS4 / 30) - 1
                                    onActivated: (index) => Chiaki.settings.fpsRemotePS4 = (index + 1) * 30
                                    visible: selectedConsole == SettingsDialog.Console.PS4
                                    KeyNavigation.up: resolutionRemotePS4
                                    KeyNavigation.left: fpsLocalPS4
                                    KeyNavigation.down: bitrateRemotePS4
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                                C.ReplayComboBox {
                                    id: fpsLocalPS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                                    currentIndex: (Chiaki.settings.fpsLocalPS5 / 30) - 1
                                    onActivated: (index) => Chiaki.settings.fpsLocalPS5 = (index + 1) * 30
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    KeyNavigation.up: resolutionLocalPS5
                                    KeyNavigation.right: fpsRemotePS5
                                    KeyNavigation.down: bitrateLocalPS5
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                                C.ReplayComboBox {
                                    id: fpsRemotePS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    model: [qsTr("30 fps"), qsTr("60 fps (Default)")]
                                    currentIndex: (Chiaki.settings.fpsRemotePS5 / 30) - 1
                                    onActivated: (index) => Chiaki.settings.fpsRemotePS5 = (index + 1) * 30
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    KeyNavigation.up: resolutionRemotePS5
                                    KeyNavigation.left: fpsLocalPS5
                                    KeyNavigation.down: bitrateRemotePS5
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }

                                Label {
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 200
                                    text: qsTr("Bitrate:")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    verticalAlignment: Text.AlignVCenter
                                }
                                RowLayout {
                                    visible: selectedConsole == SettingsDialog.Console.PS4
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    spacing: 8
                                    C.ReplaySlider {
                                        id: bitrateLocalPS4
                                        Layout.fillWidth: true
                                        visible: selectedConsole == SettingsDialog.Console.PS4
                                        property var bitrate: {
                                            var rate = 0;
                                            switch (Chiaki.settings.resolutionLocalPS4) {
                                            case 1: rate = 2; break; // 360p
                                            case 2: rate = 6; break; // 540p
                                            case 3: rate = 10; break; // 720p
                                            case 4: rate = 15; break; // 1080p
                                            }
                                            return rate;
                                        }
                                        from: 2
                                        to: 100
                                        stepSize: 1
                                        value: Chiaki.settings.bitrateLocalPS4 / 1000 ? (Chiaki.settings.bitrateLocalPS4 / 1000) : bitrate
                                        onMoved: Chiaki.settings.bitrateLocalPS4 = value * 1000;
                                        KeyNavigation.up: fpsLocalPS4
                                        KeyNavigation.down: bitrateLocalPS4
                                        KeyNavigation.priority: KeyNavigation.BeforeItem
                                    }
                                    Label {
                                        Layout.preferredWidth: 124
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.tiny
                                        font.weight: Font.DemiBold
                                        text: bitrateLocalPS4.value + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(bitrateLocalPS4.bitrate.toFixed(0))
                                        elide: Text.ElideRight
                                    }
                                }
                                RowLayout {
                                    visible: selectedConsole == SettingsDialog.Console.PS4
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    spacing: 8
                                    C.ReplaySlider {
                                        id: bitrateRemotePS4
                                        Layout.fillWidth: true
                                        visible: selectedConsole == SettingsDialog.Console.PS4
                                        property var bitrate: {
                                            var rate = 0;
                                            switch (Chiaki.settings.resolutionRemotePS4) {
                                            case 1: rate = 2; break; // 360p
                                            case 2: rate = 6; break; // 540p
                                            case 3: rate = 10; break; // 720p
                                            case 4: rate = 15; break; // 1080p
                                            }
                                            return rate;
                                        }
                                        from: 2
                                        to: 100
                                        stepSize: 1
                                        value: Chiaki.settings.bitrateRemotePS4 / 1000 ? (Chiaki.settings.bitrateRemotePS4 / 1000) : bitrate
                                        onMoved: Chiaki.settings.bitrateRemotePS4 = value * 1000;
                                        KeyNavigation.up: fpsRemotePS4
                                        KeyNavigation.down: bitrateRemotePS4
                                        KeyNavigation.priority: KeyNavigation.BeforeItem
                                    }
                                    Label {
                                        Layout.preferredWidth: 124
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.tiny
                                        font.weight: Font.DemiBold
                                        text: bitrateRemotePS4.value + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(bitrateRemotePS4.bitrate.toFixed(0))
                                        elide: Text.ElideRight
                                    }
                                }
                                RowLayout {
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    spacing: 8
                                    C.ReplaySlider {
                                        id: bitrateLocalPS5
                                        Layout.fillWidth: true
                                        visible: selectedConsole == SettingsDialog.Console.PS5
                                        property var bitrate: {
                                            var rate = 0;
                                            switch (Chiaki.settings.resolutionLocalPS5) {
                                            case 1: rate = 2; break; // 360p
                                            case 2: rate = 6; break; // 540p
                                            case 3: rate = 10; break; // 720p
                                            case 4: rate = 15; break; // 1080p
                                            }
                                            return rate;
                                        }
                                        from: 2
                                        to: 100
                                        stepSize: 1
                                        value: Chiaki.settings.bitrateLocalPS5 / 1000 ? (Chiaki.settings.bitrateLocalPS5 / 1000) : bitrate
                                        onMoved: Chiaki.settings.bitrateLocalPS5 = value * 1000;
                                        KeyNavigation.up: fpsLocalPS5
                                        KeyNavigation.down: codecLocalPS5
                                        KeyNavigation.priority: KeyNavigation.BeforeItem
                                    }
                                    Label {
                                        Layout.preferredWidth: 124
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.tiny
                                        font.weight: Font.DemiBold
                                        text: bitrateLocalPS5.value + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(bitrateLocalPS5.bitrate.toFixed(0))
                                        elide: Text.ElideRight
                                    }
                                }
                                RowLayout {
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    spacing: 8
                                    C.ReplaySlider {
                                        id: bitrateRemotePS5
                                        Layout.fillWidth: true
                                        visible: selectedConsole == SettingsDialog.Console.PS5
                                        property var bitrate: {
                                            var rate = 0;
                                            switch (Chiaki.settings.resolutionRemotePS5) {
                                            case 1: rate = 2; break; // 360p
                                            case 2: rate = 6; break; // 540p
                                            case 3: rate = 10; break; // 720p
                                            case 4: rate = 15; break; // 1080p
                                            }
                                            return rate;
                                        }
                                        from: 2
                                        to: 100
                                        stepSize: 1
                                        value: Chiaki.settings.bitrateRemotePS5 / 1000 ? (Chiaki.settings.bitrateRemotePS5 / 1000) : bitrate
                                        onMoved: Chiaki.settings.bitrateRemotePS5 = value * 1000;
                                        KeyNavigation.up: fpsRemotePS5
                                        KeyNavigation.down: codecRemotePS5
                                        KeyNavigation.priority: KeyNavigation.BeforeItem
                                    }
                                    Label {
                                        Layout.preferredWidth: 124
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.tiny
                                        font.weight: Font.DemiBold
                                        text: bitrateRemotePS5.value + qsTr(" Mbps") + qsTr(" (%1 Mbps)").arg(bitrateRemotePS5.bitrate.toFixed(0))
                                        elide: Text.ElideRight
                                    }
                                }

                                Label {
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 200
                                    text: qsTr("Codec:")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    verticalAlignment: Text.AlignVCenter
                                }
                                C.ReplayComboBox {
                                    id: codecLocalPS5
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    property bool openGlBackend: Chiaki.settings.rendererBackend === 1
                                    model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                                    currentIndex: Chiaki.settings.codecLocalPS5
                                    onActivated: (index) => Chiaki.settings.codecLocalPS5 = index
                                    KeyNavigation.up: bitrateLocalPS5
                                    KeyNavigation.right: codecRemotePS5
                                    KeyNavigation.down: codecLocalPS5
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                                C.ReplayComboBox {
                                    id: codecRemotePS5
                                    visible: selectedConsole == SettingsDialog.Console.PS5
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 300
                                    property bool openGlBackend: Chiaki.settings.rendererBackend === 1
                                    model: openGlBackend ? [qsTr("H264"), qsTr("H265 (Default)")] : [qsTr("H264"), qsTr("H265 (Default)"), qsTr("H265 HDR")]
                                    currentIndex: Chiaki.settings.codecRemotePS5
                                    onActivated: (index) => Chiaki.settings.codecRemotePS5 = index
                                    KeyNavigation.up: bitrateRemotePS5
                                    KeyNavigation.left: codecLocalPS5
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Fine tuning")

                            SettingsRow {
                                label: qsTr("AV reorder timeout")
                                hint: qsTr("Default: %1").arg("16000 µs") + "  ·  " + qsTr("Max time in microseconds to wait for a lost video packet before skipping ahead. Lower = less latency on lossy links, but more FEC failures.")
                                C.ReplayTextField {
                                    Layout.preferredWidth: 170
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.avReorderTimeoutUs
                                    error: text.length > 0 && !validate()
                                    function validate() {
                                        if (text.length === 0)
                                            return true;
                                        if (!/^[0-9]+$/.test(text))
                                            return false;
                                        var n = parseInt(text, 10);
                                        return n === 0 || (n >= 1000 && n <= 100000);
                                    }
                                    onEditingFinished: {
                                        if (validate())
                                            Chiaki.settings.avReorderTimeoutUs = text.length === 0 ? 0 : parseInt(text, 10);
                                        text = Qt.binding(function() { return Chiaki.settings.avReorderTimeoutUs });
                                    }
                                }
                                Label {
                                    text: "µs"
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                    Layout.preferredWidth: 28
                                }
                            }

                            SettingsRow {
                                label: qsTr("Audio jitter prefill")
                                hint: qsTr("Default: %1").arg(qsTr("%1 frames").arg(3)) + "  ·  " + qsTr("Audio frames buffered before playback starts. Lower = less audio latency, more risk of gaps on packet loss.")
                                C.ReplayTextField {
                                    Layout.preferredWidth: 170
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.audioJitterPrefill
                                    error: text.length > 0 && !validate()
                                    function validate() {
                                        if (text.length === 0)
                                            return true;
                                        if (!/^[0-9]+$/.test(text))
                                            return false;
                                        var n = parseInt(text, 10);
                                        return n <= 8;
                                    }
                                    onEditingFinished: {
                                        if (validate())
                                            Chiaki.settings.audioJitterPrefill = text.length === 0 ? 0 : parseInt(text, 10);
                                        text = Qt.binding(function() { return Chiaki.settings.audioJitterPrefill });
                                    }
                                }
                                Label {
                                    text: qsTr("frames")
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                    Layout.preferredWidth: 46
                                }
                            }

                            SettingsRow {
                                label: qsTr("Audio jitter buffer size")
                                hint: qsTr("Default: %1").arg(qsTr("%1 frames").arg(8)) + "  ·  " + qsTr("Max audio frames held in the jitter buffer (hard max 8). Lower = less audio latency.")
                                C.ReplayTextField {
                                    Layout.preferredWidth: 170
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.audioJitterBufferSize
                                    error: text.length > 0 && !validate()
                                    function validate() {
                                        if (text.length === 0)
                                            return true;
                                        if (!/^[0-9]+$/.test(text))
                                            return false;
                                        var n = parseInt(text, 10);
                                        return n <= 8;
                                    }
                                    onEditingFinished: {
                                        if (validate())
                                            Chiaki.settings.audioJitterBufferSize = text.length === 0 ? 0 : parseInt(text, 10);
                                        text = Qt.binding(function() { return Chiaki.settings.audioJitterBufferSize });
                                    }
                                }
                                Label {
                                    text: qsTr("frames")
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                    Layout.preferredWidth: 46
                                }
                            }

                            SettingsRow {
                                label: qsTr("IDR retry interval")
                                hint: qsTr("Default: %1").arg("1000 ms") + "  ·  " + qsTr("How often (ms) a keyframe is re-requested while waiting after a FEC failure. Lower = faster recovery after heavy loss.")
                                C.ReplayTextField {
                                    Layout.preferredWidth: 170
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.idrRetryIntervalMs
                                    error: text.length > 0 && !validate()
                                    function validate() {
                                        if (text.length === 0)
                                            return true;
                                        if (!/^[0-9]+$/.test(text))
                                            return false;
                                        var n = parseInt(text, 10);
                                        return n === 0 || (n >= 50 && n <= 10000);
                                    }
                                    onEditingFinished: {
                                        if (validate())
                                            Chiaki.settings.idrRetryIntervalMs = text.length === 0 ? 0 : parseInt(text, 10);
                                        text = Qt.binding(function() { return Chiaki.settings.idrRetryIntervalMs });
                                    }
                                }
                                Label {
                                    text: "ms"
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                    Layout.preferredWidth: 28
                                }
                            }

                            SettingsRow {
                                label: qsTr("Congestion report interval")
                                hint: qsTr("Default: %1").arg("200 ms") + "  ·  " + qsTr("How often (ms) packet-loss stats are reported to the console. Lower = faster reaction to congestion.")
                                C.ReplayTextField {
                                    Layout.preferredWidth: 170
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.congestionControlIntervalMs
                                    error: text.length > 0 && !validate()
                                    function validate() {
                                        if (text.length === 0)
                                            return true;
                                        if (!/^[0-9]+$/.test(text))
                                            return false;
                                        var n = parseInt(text, 10);
                                        return n === 0 || (n >= 20 && n <= 5000);
                                    }
                                    onEditingFinished: {
                                        if (validate())
                                            Chiaki.settings.congestionControlIntervalMs = text.length === 0 ? 0 : parseInt(text, 10);
                                        text = Qt.binding(function() { return Chiaki.settings.congestionControlIntervalMs });
                                    }
                                }
                                Label {
                                    text: "ms"
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                    Layout.preferredWidth: 28
                                }
                            }

                            SettingsRow {
                                label: qsTr("Controller poll interval")
                                hint: qsTr("Default: %1").arg("4 ms") + "  ·  " + qsTr("How often (ms) gamepads are polled. Lower = less input latency (1–4 ms recommended).")
                                showDivider: false
                                C.ReplayTextField {
                                    Layout.preferredWidth: 170
                                    horizontalAlignment: Text.AlignRight
                                    text: Chiaki.settings.inputPollIntervalMs
                                    error: text.length > 0 && !validate()
                                    function validate() {
                                        if (!/^[0-9]+$/.test(text))
                                            return false;
                                        var n = parseInt(text, 10);
                                        return n >= 1 && n <= 100;
                                    }
                                    onEditingFinished: {
                                        if (validate())
                                            Chiaki.settings.inputPollIntervalMs = parseInt(text, 10);
                                        text = Qt.binding(function() { return Chiaki.settings.inputPollIntervalMs });
                                    }
                                    lastInFocusChain: true
                                }
                                Label {
                                    text: "ms"
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.small
                                    Layout.preferredWidth: 28
                                }
                            }
                        }

                    }
                }
            }

            // ============================================================ Audio and Wifi
            Item {
                onVisibleChanged: if (visible) Chiaki.settings.refreshAudioDevices()

                Flickable {
                    id: audiowifiFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: audiowifiLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: audiowifiFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: audiowifiFlick.contentHeight > audiowifiFlick.height
                    }
                    ColumnLayout {
                        id: audiowifiLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        SettingsCard {
                            title: qsTr("Audio devices")

                            SettingsRow {
                                label: qsTr("Output Device:")
                                hint: qsTr("Default: %1").arg(qsTr("Auto"))
                                C.ReplayComboBox {
                                    id: audioOutDevice
                                    Layout.preferredWidth: 320
                                    firstInFocusChain: true
                                    model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioOutDevices)
                                    currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioOutDevice))
                                    onActivated: (index) => Chiaki.settings.audioOutDevice = index ? model[index] : ""
                                    KeyNavigation.down: audioInDevice
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                            }

                            SettingsRow {
                                label: qsTr("Input Device:")
                                hint: qsTr("Default: %1").arg(qsTr("Auto"))
                                C.ReplayComboBox {
                                    id: audioInDevice
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Auto")].concat(Chiaki.settings.availableAudioInDevices)
                                    currentIndex: Math.max(0, model.indexOf(Chiaki.settings.audioInDevice))
                                    onActivated: (index) => Chiaki.settings.audioInDevice = index ? model[index] : ""
                                    KeyNavigation.up: audioOutDevice
                                    KeyNavigation.down: audioBufferSizeSlider
                                    KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                }
                            }

                            SettingsRow {
                                label: qsTr("Audio Buffer Size:")
                                hint: qsTr("Default: %1").arg("50 ms")
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: audioBufferSizeSlider
                                        Layout.fillWidth: true
                                        from: 1
                                        to: 10
                                        stepSize: 1
                                        value: Chiaki.settings.audioBufferSize / 1920 ? (Chiaki.settings.audioBufferSize / 1920) : 5
                                        onMoved: Chiaki.settings.audioBufferSize = value * 1920;
                                        KeyNavigation.up: audioInDevice
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: (audioBufferSizeSlider.value * 10).toFixed(0) + qsTr(" ms")
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Audio Volume:")
                                hint: qsTr("Default: %1").arg("100%")
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: audioVolumeSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 128
                                        stepSize: 1
                                        value: Chiaki.settings.audioVolume
                                        onMoved: Chiaki.settings.audioVolume = value
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: ((audioVolumeSlider.value / 128.0) * 100).toFixed(0) + qsTr("% volume")
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Start Mic Unmuted:")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.startMicUnmuted
                                    onToggled: Chiaki.settings.startMicUnmuted = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Speech Processing:")
                                hint: qsTr("Noise suppression + echo cancellation") + "  ·  " + qsTr("Default: %1").arg(qsTr("Off"))
                                visible: typeof Chiaki.settings.speechProcessing !== "undefined"
                                showDivider: !(typeof Chiaki.settings.speechProcessing !== "undefined" && Chiaki.settings.speechProcessing)
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.speechProcessing
                                    onToggled: Chiaki.settings.speechProcessing = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Noise To Suppress:")
                                hint: qsTr("Default: %1").arg("6 dB")
                                visible: typeof Chiaki.settings.speechProcessing !== "undefined" && Chiaki.settings.speechProcessing
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: noiseSuppressSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 60
                                        stepSize: 1
                                        value: Chiaki.settings.noiseSuppressLevel
                                        onMoved: Chiaki.settings.noiseSuppressLevel = value
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: qsTr("%1 dB").arg(noiseSuppressSlider.value)
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Echo To Suppress:")
                                hint: qsTr("Default: %1").arg("30 dB")
                                visible: typeof Chiaki.settings.speechProcessing !== "undefined" && Chiaki.settings.speechProcessing
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: echoSuppressSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 60
                                        stepSize: 1
                                        value: Chiaki.settings.echoSuppressLevel
                                        onMoved: Chiaki.settings.echoSuppressLevel = value
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: qsTr("%1 dB").arg(echoSuppressSlider.value)
                                    }
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Network")

                            SettingsRow {
                                label: qsTr("Weak Wifi Notification:")
                                hint: qsTr("Default: %1").arg("3%")
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: wifiDroppedNotifSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 100
                                        stepSize: 1
                                        value: Chiaki.settings.wifiDroppedNotif
                                        onMoved: Chiaki.settings.wifiDroppedNotif = value
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: qsTr(">= %1% dropped packets").arg(wifiDroppedNotifSlider.value)
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Packet Loss Reported Max:")
                                hint: qsTr("Default: %1").arg("5%")
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: packetLossSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 100
                                        stepSize: 1
                                        value: Chiaki.settings.packetLossReportedMax
                                        onMoved: Chiaki.settings.packetLossReportedMax = value
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: qsTr("%1% packet loss").arg(packetLossSlider.value)
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Request IDR Frame on FEC Failure")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.iDROnFECFailureEnabled
                                    onToggled: Chiaki.settings.iDROnFECFailureEnabled = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Show Stream Stats During Gameplay")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                showDivider: false
                                C.ReplaySwitch {
                                    checked: Chiaki.settings.showStreamStats
                                    onToggled: Chiaki.settings.showStreamStats = checked
                                    lastInFocusChain: true
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================ Consoles
            Item {
                Flickable {
                    id: consolesFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: consolesLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: consolesFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: consolesFlick.contentHeight > consolesFlick.height
                    }
                    ColumnLayout {
                        id: consolesLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 16

                            Label {
                                text: qsTr("Consoles")
                                color: Theme.text
                                font.pixelSize: Theme.h2
                                font.weight: Font.DemiBold
                            }
                            Item { Layout.fillWidth: true }
                            C.ReplayButton {
                                id: registerNewButton
                                accent: true
                                text: qsTr("Register New")
                                firstInFocusChain: true
                                onClicked: root.showRegistDialog("255.255.255.255", true)
                            }
                        }

                        SettingsCard {
                            title: qsTr("Registered Consoles")

                            Label {
                                visible: consolesView.count === 0
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                Layout.bottomMargin: 8
                                text: qsTr("No registered console yet.")
                                color: Theme.textFaint
                                font.pixelSize: Theme.small
                            }

                            ListView {
                                id: consolesView
                                Layout.fillWidth: true
                                Layout.preferredHeight: consolesView.count > 0 ? Math.min(consolesView.count * 80 - 8, 3 * 80 - 8) : 0
                                visible: consolesView.count > 0
                                spacing: 8
                                clip: true
                                keyNavigationEnabled: false
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: ScrollBar {
                                    id: consolesScrollbar
                                    policy: ScrollBar.AlwaysOn
                                    visible: consolesView.contentHeight > consolesView.height
                                }
                                model: Chiaki.settings.registeredHosts
                                delegate: Rectangle {
                                    width: ListView.view ? ListView.view.width : 0
                                    height: 72
                                    radius: Theme.radiusSmall
                                    color: Theme.surfaceHover
                                    border.width: 1
                                    border.color: Theme.border

                                    RowLayout {
                                        anchors {
                                            fill: parent
                                            leftMargin: 14
                                            rightMargin: 12
                                        }
                                        spacing: 12

                                        Rectangle {
                                            Layout.preferredWidth: 42
                                            Layout.preferredHeight: 42
                                            radius: 11
                                            color: Theme.accentSoft
                                            border.width: 1
                                            border.color: Theme.accent
                                            Label {
                                                anchors.centerIn: parent
                                                text: modelData.ps5 ? "PS5" : "PS4"
                                                color: Theme.accent
                                                font.pixelSize: Theme.tiny
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: 2
                                            Label {
                                                Layout.fillWidth: true
                                                text: modelData.name
                                                color: Theme.text
                                                font.pixelSize: Theme.body
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            Label {
                                                Layout.fillWidth: true
                                                text: Chiaki.settings.streamerMode ? qsTr("hidden") : modelData.mac
                                                color: Theme.textFaint
                                                font.pixelSize: Theme.tiny
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Label {
                                            text: qsTr("Auto-Connect")
                                            color: Theme.textMuted
                                            font.pixelSize: Theme.small
                                        }

                                        C.ReplaySwitch {
                                            id: autoConnectButton
                                            firstInFocusChain: false
                                            lastInFocusChain: false
                                            property bool lastDownInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2
                                            checked: Chiaki.settings.autoConnectMac == modelData.mac
                                            onToggled: Chiaki.settings.autoConnectMac = checked ? modelData.mac : "";

                                            Keys.onPressed: (event) => {
                                                switch (event.key) {
                                                case Qt.Key_Right:
                                                    if (!lastInFocusChain) {
                                                        let item = nextItemInFocusChain();
                                                        if (item)
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                        event.accepted = true;
                                                    }
                                                    break;
                                                case Qt.Key_Up:
                                                    if (!firstInFocusChain) {
                                                        let item = nextItemInFocusChain(false);
                                                        if (item) {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        }
                                                        let count = index > 0 ? 2: 0;
                                                        for(var i = 0; i < count; i++)
                                                        {
                                                            let item2 = item.nextItemInFocusChain(false);
                                                            if (item)
                                                            {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                dialog.ensureItemVisibleInFlick(consolesView, item);
                                                                item = item2;
                                                            }
                                                        }
                                                        event.accepted = true;
                                                    }
                                                    break;
                                                case Qt.Key_Down:
                                                    if (!lastDownInFocusChain) {
                                                        let item = nextItemInFocusChain();
                                                        if (item) {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            dialog.ensureItemVisibleInFlick(consolesView, item);
                                                        }
                                                        let count = 2;
                                                        for(var i = 0; i < count; i++)
                                                        {
                                                            let item2 = item.nextItemInFocusChain();
                                                            if (item)
                                                            {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                dialog.ensureItemVisibleInFlick(consolesView, item);
                                                                item = item2;
                                                            }
                                                        }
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
                                        }

                                        C.ReplayButton {
                                            id: deleteConsoleButton
                                            firstInFocusChain: false
                                            lastInFocusChain: index > consolesView.count + hiddenConsolesView.count - 2
                                            danger: true
                                            text: qsTr("Delete")

                                            Keys.onPressed: (event) => {
                                                switch (event.key) {
                                                    case Qt.Key_Left:
                                                        if (!firstInFocusChain) {
                                                            let item = nextItemInFocusChain(false);
                                                            if (item)
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Up:
                                                        if (!firstInFocusChain)
                                                        {
                                                            let item = nextItemInFocusChain(false);
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            }
                                                            let count = 2;
                                                            for(var i = 0; i < count; i++)
                                                            {
                                                                let item2 = item.nextItemInFocusChain(false);
                                                                if (item)
                                                                {
                                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                                    item = item2;
                                                                }
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Down:
                                                        if (!lastInFocusChain) {
                                                            let item = nextItemInFocusChain();
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                dialog.ensureItemVisibleInFlick(consolesView, item);
                                                            }
                                                            let count = index < consolesView.count - 1 ? 2: 0;
                                                            for(var i = 0; i < count; i++)
                                                            {
                                                                let item2 = item.nextItemInFocusChain();
                                                                if (item)
                                                                {
                                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                                    dialog.ensureItemVisibleInFlick(consolesView, item);
                                                                    item = item2;
                                                                }
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Return:
                                                        if (visualFocus) {
                                                            clicked();
                                                        }
                                                        event.accepted = true;
                                                        break;
                                                }
                                            }
                                            onClicked: root.showConfirmDialog(qsTr("Delete Console"), qsTr("Are you sure you want to delete this console?"), () => Chiaki.settings.deleteRegisteredHost(index));
                                        }
                                    }
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Hidden Consoles")
                            visible: hiddenConsolesView.count > 0

                            ListView {
                                id: hiddenConsolesView
                                Layout.fillWidth: true
                                Layout.preferredHeight: hiddenConsolesView.count > 0 ? Math.min(hiddenConsolesView.count * 80 - 8, 3 * 80 - 8) : 0
                                visible: hiddenConsolesView.count > 0
                                spacing: 8
                                clip: true
                                keyNavigationEnabled: false
                                boundsBehavior: Flickable.StopAtBounds
                                ScrollBar.vertical: ScrollBar {
                                    id: hiddenConsolesScrollbar
                                    policy: ScrollBar.AlwaysOn
                                    visible: hiddenConsolesView.contentHeight > hiddenConsolesView.height
                                }
                                model: Chiaki.hiddenHosts
                                delegate: Rectangle {
                                    width: ListView.view ? ListView.view.width : 0
                                    height: 72
                                    radius: Theme.radiusSmall
                                    color: Theme.surfaceHover
                                    border.width: 1
                                    border.color: Theme.border

                                    RowLayout {
                                        anchors {
                                            fill: parent
                                            leftMargin: 16
                                            rightMargin: 12
                                        }
                                        spacing: 12

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignVCenter
                                            spacing: 2
                                            Label {
                                                Layout.fillWidth: true
                                                text: modelData.name
                                                color: Theme.text
                                                font.pixelSize: Theme.body
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }
                                            Label {
                                                Layout.fillWidth: true
                                                text: Chiaki.settings.streamerMode ? qsTr("hidden") : modelData.mac
                                                color: Theme.textFaint
                                                font.pixelSize: Theme.tiny
                                                elide: Text.ElideRight
                                            }
                                        }

                                        C.ReplayButton {
                                            id: unhideConsoleButton
                                            firstInFocusChain: false
                                            lastInFocusChain: index > hiddenConsolesView.count - 2
                                            text: qsTr("Unhide")

                                            Keys.onPressed: (event) => {
                                                switch (event.key) {
                                                    case Qt.Key_Up:
                                                        if (!firstInFocusChain)
                                                        {
                                                            let item = nextItemInFocusChain(false);
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Down:
                                                        if (!lastInFocusChain) {
                                                            let item = nextItemInFocusChain();
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                dialog.ensureItemVisibleInFlick(hiddenConsolesView, item);
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Return:
                                                        if (visualFocus) {
                                                            clicked();
                                                        }
                                                        event.accepted = true;
                                                        break;
                                                }
                                            }
                                            onClicked: root.showConfirmDialog(qsTr("Unhide Console"), qsTr("Are you sure you want to unhide this console?"), () => Chiaki.unhideHost(modelData.mac));
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================ Keys
            Item {
                id: controllerMapping

                RowLayout {
                    anchors.fill: parent
                    anchors {
                        topMargin: 16
                        bottomMargin: 16
                        leftMargin: 28
                        rightMargin: 28
                    }
                    spacing: 16

                    Flickable {
                        id: keysFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        contentWidth: width
                        contentHeight: keysCard.height + 24
                        flickableDirection: Flickable.VerticalFlick
                        boundsBehavior: Flickable.StopAtBounds
                        SettingsWheel { flick: keysFlick }
                        function ensureItemVisible(item) {
                            if (!item)
                                return;
                            const top = item.mapToItem(keysGrid, 0, 0).y;
                            const bottom = top + item.height;
                            if (top < contentY)
                                contentY = top;
                            else if (bottom > contentY + height)
                                contentY = bottom - height;
                        }
                        ScrollBar.vertical: SettingsScrollBar {
                            policy: ScrollBar.AlwaysOn
                            visible: keysFlick.contentHeight > keysFlick.height
                        }

                        Rectangle {
                            id: keysCard
                            width: keysGrid.width + 36
                            height: keysGrid.height + 36
                            anchors {
                                top: parent.top
                                topMargin: 8
                                horizontalCenter: parent.horizontalCenter
                            }
                            radius: Theme.radius
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.border

                            GridLayout {
                                id: keysGrid
                                anchors.centerIn: parent
                                columns: keysFlick.width >= 1000 ? 3 : 2
                                rowSpacing: 8
                                columnSpacing: 12

                                C.ReplayButton {
                                    id: resetAllKeys
                                    accent: true
                                    text: qsTr("Reset All Keys")
                                    Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                    firstInFocusChain: true
                                    lastInFocusChain: false
                                    onClicked: Chiaki.settings.clearKeyMapping()
                                    onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                                    Keys.onPressed: (event) => {
                                        switch (event.key) {
                                        case Qt.Key_Down:
                                            if (!lastInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                }
                                                for(var i = 0; i < keysGrid.columns; i++)
                                                {
                                                    let item2 = item.nextItemInFocusChain();
                                                    if (item)
                                                    {
                                                        item.forceActiveFocus(Qt.TabFocusReason);
                                                        keysFlick.ensureItemVisible(item);
                                                        item = item2;
                                                    }
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Right:
                                            if (!lastInFocusChain) {
                                                let item = nextItemInFocusChain();
                                                if (item) {
                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                    keysFlick.ensureItemVisible(item);
                                                }
                                                event.accepted = true;
                                            }
                                            break;
                                        case Qt.Key_Return:
                                            if (visualFocus) {
                                                clicked();
                                            }
                                            event.accepted = true;
                                            break;
                                        }
                                    }
                                }

                                RowLayout {
                                    spacing: 10
                                    Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                    Label {
                                        text: qsTr("Keyboard as controller")
                                        color: Theme.text
                                        font.pixelSize: Theme.body
                                    }
                                    C.ReplaySwitch {
                                        id: keyboardEnabledSwitch
                                        checked: Chiaki.settings.keyboardEnabled
                                        onToggled: Chiaki.settings.keyboardEnabled = checked
                                        firstInFocusChain: false
                                        lastInFocusChain: false
                                        onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                                        Keys.onPressed: (event) => {
                                            switch (event.key) {
                                                case Qt.Key_Left:
                                                    if (!firstInFocusChain) {
                                                        let item = nextItemInFocusChain(false);
                                                        if (item) {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                        }
                                                        event.accepted = true;
                                                    }
                                                    break;
                                                case Qt.Key_Right:
                                                    if (!lastInFocusChain) {
                                                        let item = nextItemInFocusChain();
                                                        if (item) {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                        }
                                                        event.accepted = true;
                                                    }
                                                    break;
                                                case Qt.Key_Down:
                                                    if (!lastInFocusChain) {
                                                        let item = nextItemInFocusChain();
                                                        if (item) {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                        }
                                                        for(var i = 0; i < keysGrid.columns; i++)
                                                        {
                                                            let item2 = item.nextItemInFocusChain();
                                                            if (item)
                                                            {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                keysFlick.ensureItemVisible(item);
                                                                item = item2;
                                                            }
                                                        }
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
                                    }
                                }

                                RowLayout {
                                    spacing: 10
                                    Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                                    Label {
                                        text: qsTr("Enable Mouse Touchpad")
                                        color: Theme.text
                                        font.pixelSize: Theme.body
                                    }
                                    C.ReplaySwitch {
                                        id: mouseTouchSwitch
                                        checked: Chiaki.settings.mouseTouchEnabled
                                        onToggled: Chiaki.settings.mouseTouchEnabled = checked
                                        firstInFocusChain: false
                                        lastInFocusChain: false
                                        onActiveFocusChanged: if (activeFocus) keysFlick.ensureItemVisible(this)

                                        Keys.onPressed: (event) => {
                                            switch (event.key) {
                                                case Qt.Key_Left:
                                                    if (!firstInFocusChain) {
                                                        let item = nextItemInFocusChain(false);
                                                        if (item) {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                        }
                                                        event.accepted = true;
                                                    }
                                                    break;
                                                case Qt.Key_Down:
                                                    if (!lastInFocusChain) {
                                                        let item = nextItemInFocusChain();
                                                        if (item) {
                                                            item.forceActiveFocus(Qt.TabFocusReason);
                                                            keysFlick.ensureItemVisible(item);
                                                        }
                                                        for(var i = 0; i < keysGrid.columns; i++)
                                                        {
                                                            let item2 = item.nextItemInFocusChain();
                                                            if (item)
                                                            {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                keysFlick.ensureItemVisible(item);
                                                                item = item2;
                                                            }
                                                        }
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
                                    }
                                }

                                Repeater {
                                    id: chiakiKeys
                                    model: Chiaki.settings.controllerMapping

                                    RowLayout {
                                        spacing: 10

                                        Label {
                                            Layout.preferredWidth: 175
                                            elide: Text.ElideRight
                                            text: modelData.buttonName
                                            color: Theme.text
                                            font.pixelSize: Theme.body
                                        }

                                        C.ReplayButton {
                                            firstInFocusChain: false
                                            lastInFocusChain: index == (chiakiKeys.count - 1)
                                            Layout.preferredWidth: 112
                                            Layout.preferredHeight: 38
                                            text: modelData.keyName
                                            onActiveFocusChanged: {
                                                if (activeFocus) {
                                                    keysFlick.ensureItemVisible(this);
                                                    padPreview.highlightButton = modelData.buttonValue;
                                                }
                                            }
                                            onHoveredChanged: {
                                                if (hovered)
                                                    padPreview.highlightButton = modelData.buttonValue;
                                            }
                                            onClicked: {
                                                keyDialog.show({
                                                    value: modelData.buttonValue,
                                                    mappingIndex: index,
                                                    callback: (name) => text = name,
                                                });
                                            }
                                            Keys.onPressed: (event) => {
                                                switch (event.key) {
                                                    case Qt.Key_Left:
                                                        if (!firstInFocusChain && ((index % keysGrid.columns) != 0)) {
                                                            let item = nextItemInFocusChain(false);
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                keysFlick.ensureItemVisible(item);
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Right:
                                                        if  (!lastInFocusChain && (index % keysGrid.columns) != (keysGrid.columns - 1)) {
                                                            let item = nextItemInFocusChain();
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                keysFlick.ensureItemVisible(item);
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Up:
                                                        if (!firstInFocusChain)
                                                        {
                                                            let item = nextItemInFocusChain(false);
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                keysFlick.ensureItemVisible(item);
                                                            }
                                                            for(var i = 0; i < keysGrid.columns; i++)
                                                            {
                                                                let item2 = item.nextItemInFocusChain(false);
                                                                if (item)
                                                                {
                                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                                    keysFlick.ensureItemVisible(item);
                                                                    item = item2;
                                                                }
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Down:
                                                        if (!lastInFocusChain && index < (chiakiKeys.count - 3)) {
                                                            let item = nextItemInFocusChain();
                                                            if (item) {
                                                                item.forceActiveFocus(Qt.TabFocusReason);
                                                                keysFlick.ensureItemVisible(item);
                                                            }
                                                            for(var i = 0; i < keysGrid.columns; i++)
                                                            {
                                                                let item2 = item.nextItemInFocusChain();
                                                                if (item)
                                                                {
                                                                    item.forceActiveFocus(Qt.TabFocusReason);
                                                                    keysFlick.ensureItemVisible(item);
                                                                    item = item2;
                                                                }
                                                            }
                                                            event.accepted = true;
                                                        }
                                                        break;
                                                    case Qt.Key_Return:
                                                        if (visualFocus) {
                                                            clicked();
                                                        }
                                                        break;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // Visual reference: a DualSense diagram that highlights the control being edited
                    Item {
                        id: padPreview
                        Layout.preferredWidth: Math.min(330, dialog.width * 0.24)
                        Layout.fillHeight: true
                        Layout.topMargin: 8
                        Layout.bottomMargin: 8

                        property int highlightButton: 1
                        property real scaleX: padImage.width / 640
                        property real scaleY: padImage.height / 400

                        // Values come from lib/include/chiaki/controller.h (ChiakiControllerButton /
                        // ChiakiControllerAnalogButton) and ControllerButtonExt in
                        // gui/include/streamsession.h (analog stick directions).
                        readonly property var specs: ({
                            1:        { kind: "circle", x: 499, y: 151, r: 22 },
                            2:        { kind: "circle", x: 527, y: 123, r: 22 },
                            4:        { kind: "circle", x: 471, y: 123, r: 22 },
                            8:        { kind: "circle", x: 499, y:  95, r: 22 },
                            16:       { kind: "circle", x: 124, y: 123, r: 18 },
                            32:       { kind: "circle", x: 162, y: 123, r: 18 },
                            64:       { kind: "circle", x: 150, y:  99, r: 18 },
                            128:      { kind: "circle", x: 150, y: 147, r: 18 },
                            256:      { kind: "rect", x: 100, y: 40, w: 136, h: 34, radius: 17 },
                            512:      { kind: "rect", x: 404, y: 40, w: 136, h: 34, radius: 17 },
                            65536:    { kind: "rect", x: 116, y: 20, w: 104, h: 34, radius: 16 },
                            131072:   { kind: "rect", x: 420, y: 20, w: 104, h: 34, radius: 16 },
                            1024:     { kind: "circle", x: 203, y: 196, r: 34 },
                            2048:     { kind: "circle", x: 449, y: 196, r: 34 },
                            4096:     { kind: "rect", x: 377, y: 184, w: 22, h: 13, radius: 6 },
                            8192:     { kind: "rect", x: 241, y: 184, w: 22, h: 13, radius: 6 },
                            16384:    { kind: "rect", x: 252, y: 80, w: 136, h: 74, radius: 10 },
                            32768:    { kind: "circle", x: 320, y: 196, r: 15 },
                            262144:   { kind: "stick", x: 203, y: 196, dir: "right" },
                            524288:   { kind: "stick", x: 203, y: 196, dir: "left" },
                            1048576:  { kind: "stick", x: 203, y: 196, dir: "up" },
                            2097152:  { kind: "stick", x: 203, y: 196, dir: "down" },
                            4194304:  { kind: "stick", x: 449, y: 196, dir: "right" },
                            8388608:  { kind: "stick", x: 449, y: 196, dir: "left" },
                            16777216: { kind: "stick", x: 449, y: 196, dir: "up" },
                            33554432: { kind: "stick", x: 449, y: 196, dir: "down" }
                        })

                        property var highlightedSpec: specs[highlightButton] ? specs[highlightButton] : null
                        property var highlightedEntry: {
                            const list = Chiaki.settings.controllerMapping;
                            for (let i = 0; i < list.length; i++) {
                                if (list[i].buttonValue === highlightButton)
                                    return list[i];
                            }
                            return null;
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: Theme.surface
                            border.color: Theme.border
                            border.width: 1
                            radius: Theme.radius
                        }

                        Label {
                            anchors {
                                top: parent.top
                                topMargin: 16
                                left: parent.left
                                right: parent.right
                                leftMargin: 18
                                rightMargin: 18
                            }
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: Theme.text
                            text: qsTr("DualSense layout")
                        }

                        Label {
                            anchors {
                                top: parent.top
                                topMargin: 40
                                left: parent.left
                                right: parent.right
                                leftMargin: 18
                                rightMargin: 18
                            }
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            font.pixelSize: 12
                            color: Theme.textMuted
                            text: qsTr("Hover a control to locate it on the controller")
                        }

                        Image {
                            id: padImage
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.verticalCenterOffset: 10
                            width: Math.min(parent.width - 30, (parent.height - 150) * 1.6)
                            height: width / 1.6
                            source: "qrc:/icons/controller-dualsense.svg"
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                        }

                        Item {
                            anchors.fill: padImage

                            Repeater {
                                model: padPreview.highlightedSpec ? [padPreview.highlightedSpec] : []

                                Item {
                                    Rectangle {
                                        visible: modelData.kind === "circle" || modelData.kind === "stick"
                                        x: (modelData.x - modelData.r) * padPreview.scaleX
                                        y: (modelData.y - modelData.r) * padPreview.scaleY
                                        width: modelData.r * 2 * padPreview.scaleX
                                        height: modelData.r * 2 * padPreview.scaleY
                                        radius: width / 2
                                        color: "#334E9BFF"
                                        border.color: "#5BA6FF"
                                        border.width: 3
                                    }

                                    Rectangle {
                                        visible: modelData.kind === "rect"
                                        x: modelData.x * padPreview.scaleX
                                        y: modelData.y * padPreview.scaleY
                                        width: modelData.w * padPreview.scaleX
                                        height: modelData.h * padPreview.scaleY
                                        radius: modelData.radius * padPreview.scaleX
                                        color: "#334E9BFF"
                                        border.color: "#5BA6FF"
                                        border.width: 3
                                    }

                                    // Direction hint for analog stick mappings
                                    Text {
                                        visible: modelData.kind === "stick"
                                        text: modelData.dir === "up" ? "▲"
                                            : modelData.dir === "down" ? "▼"
                                            : modelData.dir === "left" ? "◀" : "▶"
                                        color: "#FFFFFF"
                                        font.pixelSize: Math.max(12, 20 * padPreview.scaleX)
                                        x: (modelData.x + (modelData.dir === "left" ? -38 : modelData.dir === "right" ? 38 : 0)) * padPreview.scaleX - width / 2
                                        y: (modelData.y + (modelData.dir === "up" ? -38 : modelData.dir === "down" ? 38 : 0)) * padPreview.scaleY - height / 2
                                    }
                                }
                            }
                        }

                        Label {
                            anchors {
                                horizontalCenter: parent.horizontalCenter
                                bottom: parent.bottom
                                bottomMargin: 14
                            }
                            font.pixelSize: 14
                            font.bold: true
                            color: Theme.text
                            text: padPreview.highlightedEntry
                                ? padPreview.highlightedEntry.buttonName + "  —  " + padPreview.highlightedEntry.keyName
                                : ""
                        }
                    }
                }
            }

            // ============================================================ Controllers
            Item {
                Flickable {
                    id: controllersFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: controllersLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: controllersFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: controllersFlick.contentHeight > controllersFlick.height
                    }
                    ColumnLayout {
                        id: controllersLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        SettingsCard {
                            title: qsTr("Mapping")

                            SettingsRow {
                                label: qsTr("Change Controller Mapping")
                                C.ReplayButton {
                                    id: controllerMappingChange
                                    accent: true
                                    firstInFocusChain: true
                                    text: qsTr("Change Controller Mapping")
                                    onClicked: controllerMappingDialog.show({
                                        reset: false
                                    });
                                }
                            }

                            SettingsRow {
                                label: qsTr("Reset Controller Mapping")
                                showDivider: false
                                C.ReplayButton {
                                    id: controllerMappingReset
                                    text: qsTr("Reset Controller Mapping")
                                    onClicked: controllerMappingDialog.show({
                                        reset: true
                                    });
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Options")

                            SettingsRow {
                                label: qsTr("Background Controller Events:")
                                hint: qsTr("Process controller input when application is in background") + "  ·  " + qsTr("Default: %1").arg(qsTr("On"))
                                C.ReplaySwitch {
                                    id: backgroundController
                                    checked: Chiaki.settings.allowJoystickBackgroundEvents
                                    onToggled: Chiaki.settings.allowJoystickBackgroundEvents = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Dpad Touchpad Emulation")
                                hint: qsTr("Default: %1").arg(qsTr("On"))
                                showDivider: !Chiaki.settings.dpadTouchEnabled
                                C.ReplaySwitch {
                                    id: dpadTouch
                                    checked: Chiaki.settings.dpadTouchEnabled
                                    onToggled: Chiaki.settings.dpadTouchEnabled = checked
                                    KeyNavigation.priority: KeyNavigation.BeforeItem
                                    KeyNavigation.up: backgroundController
                                    KeyNavigation.left: dpadTouch
                                    KeyNavigation.right: dpadTouch
                                    KeyNavigation.down: {
                                        if(touchIncrement.visible)
                                            touchIncrement
                                        else
                                            posButtons
                                    }
                                }
                            }

                            SettingsRow {
                                visible: Chiaki.settings.dpadTouchEnabled
                                label: qsTr("Dpad Touch Increment:")
                                hint: qsTr("Default: %1").arg("0.3 mm")
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: touchIncrement
                                        Layout.fillWidth: true
                                        visible: Chiaki.settings.dpadTouchEnabled
                                        from: 1
                                        to: 1079
                                        stepSize: 1
                                        value: Chiaki.settings.dpadTouchIncrement
                                        onMoved: Chiaki.settings.dpadTouchIncrement = value
                                        KeyNavigation.priority: KeyNavigation.BeforeItem
                                        KeyNavigation.up: dpadTouch
                                        KeyNavigation.down: {
                                            if(dpadShortcut1.visible)
                                                dpadShortcut1
                                            else
                                                posButtons;
                                        }
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: qsTr("%1 mm").arg(touchIncrement.value / 100)
                                    }
                                }
                            }

                            ColumnLayout {
                                visible: Chiaki.settings.dpadTouchEnabled
                                Layout.fillWidth: true
                                Layout.topMargin: 10
                                Layout.bottomMargin: 10
                                spacing: 7

                                Label {
                                    text: qsTr("Dpad Regular/Touch Combo:")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                    Layout.leftMargin: 2
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    C.ReplayComboBox {
                                        id: dpadShortcut1
                                        visible: Chiaki.settings.dpadTouchEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        font.pixelSize: Theme.small
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.dpadTouchShortcut1
                                        onActivated: index => Chiaki.settings.dpadTouchShortcut1 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: touchIncrement
                                        KeyNavigation.down: posButtons
                                        KeyNavigation.left: dpadShortcut1
                                        KeyNavigation.right: dpadShortcut2
                                    }
                                    C.ReplayComboBox {
                                        id: dpadShortcut2
                                        visible: Chiaki.settings.dpadTouchEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        font.pixelSize: Theme.small
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.dpadTouchShortcut2
                                        onActivated: index => Chiaki.settings.dpadTouchShortcut2 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: touchIncrement
                                        KeyNavigation.down: posButtons
                                        KeyNavigation.left: dpadShortcut1
                                        KeyNavigation.right: dpadShortcut3
                                    }
                                    C.ReplayComboBox {
                                        id: dpadShortcut3
                                        visible: Chiaki.settings.dpadTouchEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        font.pixelSize: Theme.small
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.dpadTouchShortcut3
                                        onActivated: index => Chiaki.settings.dpadTouchShortcut3 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: touchIncrement
                                        KeyNavigation.down: posButtons
                                        KeyNavigation.left: dpadShortcut2
                                        KeyNavigation.right: dpadShortcut4
                                    }
                                    C.ReplayComboBox {
                                        id: dpadShortcut4
                                        visible: Chiaki.settings.dpadTouchEnabled
                                        Layout.fillWidth: true
                                        Layout.preferredWidth: 140
                                        font.pixelSize: Theme.small
                                        firstInFocusChain: false
                                        model: [qsTr("Not Used"), qsTr("Cross"), qsTr("Moon"), qsTr("Box"), qsTr("Pyramid"), qsTr("Dpad Left"), qsTr("Dpad Right"), qsTr("Dpad Up"), qsTr("Dpad Down"), qsTr("L1"), qsTr("R1"), qsTr("L3"), qsTr("R3"), qsTr("Options"), qsTr("Share"), qsTr("Touchpad"), qsTr("PS")]
                                        currentIndex: Chiaki.settings.dpadTouchShortcut4
                                        onActivated: index => Chiaki.settings.dpadTouchShortcut4 = index
                                        KeyNavigation.priority: popup.visible ? KeyNavigation.AfterItem : KeyNavigation.BeforeItem
                                        KeyNavigation.up: touchIncrement
                                        KeyNavigation.down: posButtons
                                        KeyNavigation.left: dpadShortcut3
                                        KeyNavigation.right: dpadShortcut4
                                    }
                                }
                                Label {
                                    text: qsTr("Default: %1").arg("L1 + R1 + D-pad Up")
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.tiny
                                    Layout.leftMargin: 2
                                }
                            }

                            SettingsRow {
                                label: qsTr("Buttons By Position:")
                                hint: qsTr("Use buttons by position instead of by label") + "  ·  " + qsTr("Default: %1").arg(qsTr("Off"))
                                C.ReplaySwitch {
                                    id: posButtons
                                    checked: Chiaki.settings.buttonsByPosition
                                    onToggled: Chiaki.settings.buttonsByPosition = checked
                                    KeyNavigation.priority: KeyNavigation.BeforeItem
                                    KeyNavigation.up: {
                                        if(dpadShortcut1.visible)
                                            dpadShortcut1
                                        else
                                            dpadTouch;
                                    }
                                    KeyNavigation.down: rumbleHaptics
                                    KeyNavigation.left: posButtons
                                    KeyNavigation.right: posButtons
                                }
                            }

                            SettingsRow {
                                label: qsTr("Rumble Haptics:")
                                hint: qsTr("Default: %1").arg(qsTr("Normal"))
                                C.ReplayComboBox {
                                    id: rumbleHaptics
                                    Layout.preferredWidth: 320
                                    model: [qsTr("Off"), qsTr("Very Weak"), qsTr("Weak"), qsTr("Normal"), qsTr("Strong"), qsTr("Very Strong")]
                                    currentIndex: Chiaki.settings.rumbleHapticsIntensity
                                    onActivated: (index) => Chiaki.settings.rumbleHapticsIntensity = index;
                                }
                            }

                            SettingsRow {
                                label: qsTr("True Haptics Intensity:")
                                hint: qsTr("Default: %1").arg(qsTr("console setting"))
                                showDivider: false
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: hapticOverride
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 2
                                        stepSize: 0.1
                                        value: Chiaki.settings.hapticOverride
                                        onMoved: Chiaki.settings.hapticOverride = value;
                                        lastInFocusChain: true
                                    }
                                    Label {
                                        Layout.preferredWidth: 120
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.tiny
                                        font.weight: Font.DemiBold
                                        text: {
                                            if(hapticOverride.value > 0.99 && hapticOverride.value < 1.01)
                                                qsTr("console setting")
                                            else
                                                (hapticOverride.value * 100).toFixed(0) + qsTr(" % console setting")
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================ Remote (PSN and Hole Punching)
            Item {
                Flickable {
                    id: remoteFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: remoteLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: remoteFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: remoteFlick.contentHeight > remoteFlick.height
                    }
                    ColumnLayout {
                        id: remoteLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        SettingsCard {
                            title: qsTr("PlayStation Network account")

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 8
                                Layout.bottomMargin: 8
                                spacing: 16

                                Label {
                                    Layout.fillWidth: true
                                    text: qsTr("PSN account")
                                    color: Theme.text
                                    font.pixelSize: Theme.body
                                }

                                C.ReplayButton {
                                    id: openPsnLogin
                                    accent: true
                                    firstInFocusChain: visible
                                    text: qsTr("Login to PSN")
                                    onClicked: {
                                        root.showPSNTokenDialog(false)
                                    }
                                    visible: !Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId
                                }

                                C.ReplayButton {
                                    id: resetPsnTokens
                                    danger: true
                                    text: qsTr("Clear PSN Token")
                                    firstInFocusChain: !openPsnLogin.visible
                                    onClicked: {
                                        Chiaki.settings.psnRefreshToken = ""
                                        Chiaki.settings.psnAuthToken = ""
                                        Chiaki.settings.psnAuthTokenExpiry = ""
                                        Chiaki.settings.psnAccountId = ""
                                        openPsnLogin.forceActiveFocus(Qt.TabFocusReason);
                                    }
                                    visible: Chiaki.settings.psnRefreshToken && Chiaki.settings.psnAuthToken && Chiaki.settings.psnAuthTokenExpiry && Chiaki.settings.psnAccountId
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Hole punching")

                            SettingsRow {
                                label: qsTr("Hole Punching Port Guessing:")
                                hint: qsTr("Force STUN port guessing") + "  ·  " + qsTr("Default: %1").arg(qsTr("Off"))
                                C.ReplaySwitch {
                                    id: holePunchGuessingCheckbox
                                    checked: Chiaki.settings.portGuessingEnabled
                                    onToggled: Chiaki.settings.portGuessingEnabled = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Port Guess Count:")
                                hint: qsTr("Default: %1").arg("75")
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: portGuessCountSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 75
                                        stepSize: 1
                                        value: Chiaki.settings.portGuessCount
                                        onMoved: Chiaki.settings.portGuessCount = value
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: portGuessCountSlider.value + qsTr(" guesses")
                                    }
                                }
                            }

                            SettingsRow {
                                label: qsTr("Port Guess Socket Count:")
                                hint: qsTr("Default: %1").arg("250")
                                showDivider: false
                                RowLayout {
                                    Layout.preferredWidth: 320
                                    spacing: 12
                                    C.ReplaySlider {
                                        id: portGuessSocketSlider
                                        Layout.fillWidth: true
                                        from: 0
                                        to: 500
                                        stepSize: 1
                                        value: Chiaki.settings.portGuessSocketCount
                                        onMoved: Chiaki.settings.portGuessSocketCount = value
                                        lastInFocusChain: true
                                    }
                                    Label {
                                        Layout.preferredWidth: 110
                                        horizontalAlignment: Text.AlignRight
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                        text: portGuessSocketSlider.value + qsTr(" sockets")
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ============================================================ Config (profile, import/export, logging)
            Item {
                Flickable {
                    id: configFlick
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    anchors.topMargin: 12
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width - 32, 1072)
                    clip: true
                    contentWidth: width
                    contentHeight: configLayout.height + 34
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { flick: configFlick }
                    ScrollBar.vertical: SettingsScrollBar {
                        policy: ScrollBar.AlwaysOn
                        visible: configFlick.contentHeight > configFlick.height
                    }
                    ColumnLayout {
                        id: configLayout
                        width: Math.min(parent.width - 32, 1040)
                        anchors {
                            top: parent.top
                            topMargin: 10
                            horizontalCenter: parent.horizontalCenter
                        }
                        spacing: 16

                        SettingsCard {
                            title: qsTr("Profile")

                            SettingsRow {
                                label: {
                                    if(Chiaki.settings.currentProfile)
                                        qsTr("Current Profile: ") + Chiaki.settings.currentProfile
                                    else
                                        qsTr("Current Profile: default")
                                }
                                showDivider: false
                                C.ReplayButton {
                                    id: profile
                                    accent: true
                                    firstInFocusChain: true
                                    text: qsTr("Manage Profiles")
                                    onClicked: root.showProfileDialog()
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Backup")

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 8
                                Layout.bottomMargin: 8
                                spacing: 10

                                C.ReplayButton {
                                    id: exportButton
                                    text: qsTr("Export settings to file")
                                    onClicked: {
                                        Chiaki.settings.exportSettings();
                                    }
                                }

                                C.ReplayButton {
                                    id: importButton
                                    text: qsTr("Import settings from file")
                                    onClicked: {
                                        Chiaki.settings.importSettings();
                                    }
                                }

                                Item { Layout.fillWidth: true }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Logging")

                            SettingsRow {
                                label: qsTr("Sanitize Logs")
                                hint: qsTr("Default: %1").arg(qsTr("On"))
                                C.ReplaySwitch {
                                    id: logSanitizeSwitch
                                    checked: Chiaki.settings.logSanitize
                                    onToggled: Chiaki.settings.logSanitize = checked
                                }
                            }

                            SettingsRow {
                                label: qsTr("Verbose Logging")
                                hint: qsTr("Default: %1").arg(qsTr("Off"))
                                showDivider: false
                                C.ReplaySwitch {
                                    id: logVerboseSwitch
                                    checked: Chiaki.settings.logVerbose
                                    lastInFocusChain: true
                                    onToggled: Chiaki.settings.logVerbose = checked
                                }
                            }
                        }

                        SettingsCard {
                            title: qsTr("Application")

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 8
                                Layout.bottomMargin: 8
                                spacing: 10

                                C.ReplayButton {
                                    id: aboutButton
                                    text: qsTr("About Replay")
                                    onClicked: aboutDialog.open()
                                }

                                Item { Layout.fillWidth: true }
                            }
                        }
                    }
                }
            }

        } // StackLayout

        Connections {
            target: dialog.Window.window
            function onActiveFocusItemChanged() {
                dialog.ensureActiveFocusVisible()
            }
        }

        Item {
            Timer {
                id: openTimer
                interval: 100
                running: false
                onTriggered: {
                    if(controllerMappingDialog.resetMapping)
                    {
                        if(!Chiaki.controllerMappingDefaultMapping)
                        {
                            quitControllerMapping = false;
                            Chiaki.controllerMappingReset();
                        }
                        controllerMappingDialog.close();
                    }
                    else
                    {
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                        root.showControllerMappingDialog();
                        quitControllerMapping = false;
                        controllerMappingDialog.resetFocus = false;
                        controllerMappingDialog.close();
                    }
                }
            }
        }

        Dialog {
            id: aboutDialog
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("About Replay")
            modal: true
            standardButtons: Dialog.Ok
            Material.roundedScale: Material.MediumScale
            onAboutToHide: aboutButton.forceActiveFocus(Qt.TabFocusReason)

            ColumnLayout {
                spacing: 24
                onVisibleChanged: if (visible) forceActiveFocus(Qt.TabFocusReason)
                Keys.onReturnPressed: aboutDialog.close()
                Keys.onEscapePressed: aboutDialog.close()

                RowLayout {
                    spacing: 32

                    Image {
                        Layout.preferredWidth: 120
                        Layout.alignment: Qt.AlignTop
                        fillMode: Image.PreserveAspectFit
                        verticalAlignment: Image.AlignTop
                        source: "qrc:icons/replay-icon.svg"
                    }

                    Label {
                        Layout.preferredWidth: 520
                        verticalAlignment: Text.AlignTop
                        wrapMode: Text.Wrap
                        textFormat: Text.RichText
                        text: "<h1>Replay</h1>"
                            + "<p>" + qsTr("Remote Play client for PS4 and PS5, free and open source.") + "</p>"
                            + "<p>" + qsTr("Built on chiaki-ng %1 by Street Pea, itself a fork of Chiaki by Florian Markl (version 2.1.1).").arg(Qt.application.version) + "</p>"
                            + "<p>" + qsTr("This program is free software: you can redistribute it and/or modify it under the terms of the GNU Affero General Public License version 3 as published by the Free Software Foundation.") + "</p>"
                            + "<p>" + qsTr("This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.") + "</p>"
                    }
                }

                ColumnLayout {
                    spacing: 10
                    Layout.fillWidth: true

                    Rectangle { height: 1; color: Theme.border; Layout.fillWidth: true }

                    Label {
                        text: qsTr("Updates")
                        font.weight: Font.DemiBold
                        font.pixelSize: Theme.body
                        color: Theme.text
                    }
                    Label {
                        text: qsTr("Current version: %1 (commit %2) — repository: %3")
                            .arg(Chiaki.updater.currentVersion).arg(Chiaki.updater.currentSha).arg(Chiaki.updater.repo)
                        color: Theme.textMuted
                        font.pixelSize: Theme.tiny
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        spacing: 12
                        Layout.fillWidth: true
                        Label {
                            text: qsTr("Check for updates automatically at startup")
                            color: Theme.text
                            font.pixelSize: Theme.body
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                        }
                        C.ReplaySwitch {
                            checked: Chiaki.settings.autoUpdateCheck
                            onToggled: Chiaki.settings.autoUpdateCheck = checked
                        }
                    }
                    Label {
                        color: Theme.textMuted
                        font.pixelSize: Theme.small
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                        text: {
                            switch(Chiaki.updater.state) {
                                case UpdateManager.Checking: return qsTr("Checking for updates…")
                                case UpdateManager.NoUpdate: return qsTr("You are up to date.")
                                case UpdateManager.UpdateAvailable: return qsTr("Update available: %1 (version %2)").arg(Chiaki.updater.latestTag).arg(Chiaki.updater.latestVersion)
                                case UpdateManager.Downloading: return qsTr("Downloading %1… %2%").arg(Chiaki.updater.assetName).arg(Chiaki.updater.downloadProgress)
                                case UpdateManager.Downloaded: return qsTr("Downloaded %1 — ready to install.").arg(Chiaki.updater.assetName)
                                case UpdateManager.NotSupported: return qsTr("No self-update available for this install type (Flatpak / package / from source) — use the release page.")
                                case UpdateManager.Error: return qsTr("Error: %1").arg(Chiaki.updater.errorString)
                                default: return ""
                            }
                        }
                    }
                    ProgressBar {
                        visible: Chiaki.updater.state === UpdateManager.Downloading
                        from: 0; to: 100; value: Chiaki.updater.downloadProgress
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        spacing: 8
                        C.ReplayButton {
                            text: qsTr("Check now")
                            enabled: Chiaki.updater.state !== UpdateManager.Checking && Chiaki.updater.state !== UpdateManager.Downloading
                            onClicked: Chiaki.updater.checkForUpdates(true)
                        }
                        C.ReplayButton {
                            accent: true
                            text: qsTr("Download update")
                            visible: Chiaki.updater.state === UpdateManager.UpdateAvailable
                            onClicked: Chiaki.updater.downloadUpdate()
                        }
                        C.ReplayButton {
                            accent: true
                            text: qsTr("Install & restart")
                            visible: Chiaki.updater.state === UpdateManager.Downloaded
                            onClicked: Chiaki.updater.installUpdate()
                        }
                        C.ReplayButton {
                            text: qsTr("Release page")
                            onClicked: Chiaki.updater.openReleasePage()
                        }
                        C.ReplayButton {
                            text: qsTr("Dismiss")
                            visible: Chiaki.updater.updateAvailable && Chiaki.updater.latestTag !== Chiaki.updater.dismissedTag
                            onClicked: Chiaki.updater.dismissUpdate()
                        }
                    }
                }
            }
        }

        Dialog {
            id: keyDialog
            focus: false
            property int buttonValue
            property var buttonCallback
            property var keysIndex
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Key Capture")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.CloseOnPressOutside
            onOpened: keyLabel.forceActiveFocus(Qt.TabFocusReason)
            onClosed: {
                let item = chiakiKeys.itemAt(keysIndex)
                if(item)
                {
                    let item2 = item.children[1];
                    if(item2)
                        item2.forceActiveFocus(Qt.TabFocusReason);
                }
                keyLabel.focus = false;
                focus = false;
            }
            Material.roundedScale: Material.MediumScale

            function show(opts) {
                buttonValue = opts.value;
                buttonCallback = opts.callback;
                keysIndex = opts.mappingIndex;
                open();
            }

            Label {
                id: keyLabel
                focus: true
                text: qsTr("Press any key to configure button or click close")
                Keys.onReleased: (event) => {
                    var name = Chiaki.settings.changeControllerKey(keyDialog.buttonValue, event.key);
                    keyDialog.buttonCallback(name);
                    keyDialog.close();
                }
            }
        }

        Dialog {
            id: controllerMappingDialog
            property bool resetFocus: true
            property bool resetMapping: false
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Controller Capture")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.CloseOnPressOutside
            onOpened: {
                controllerLabel.forceActiveFocus(Qt.TabFocusReason);
                Chiaki.beginControllerMapping(resetMapping);
            }
            onClosed: {
                if(resetFocus)
                {
                    if(resetMapping)
                        controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                    else
                        controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                    focus = false;
                }
                else
                {
                    resetFocus = true;
                    focus = false;
                }
                if(quitControllerMapping)
                    Chiaki.controllerMappingQuit();
                else
                    quitControllerMapping = true;
            }
            Material.roundedScale: Material.MediumScale

            function show(opts) {
                resetMapping = opts.reset;
                open();
            }
            Label {
                id: controllerLabel
                text: qsTr("Choose the controller by pressing any button on the controller")
            }
        }

        Dialog {
            id: steamControllerMappingDialog
            property bool resetMapping: false
            parent: Overlay.overlay
            x: Math.round((root.width - width) / 2)
            y: Math.round((root.height - height) / 2)
            title: qsTr("Controller Managed by Steam")
            modal: true
            standardButtons: Dialog.Close
            closePolicy: Popup.NoAutoClose
            onOpened: {
                steamLabel.forceActiveFocus(Qt.TabFocusReason);
            }
            onClosed: {
                if(resetMapping)
                    controllerMappingReset.forceActiveFocus(Qt.TabFocusReason);
                else
                    controllerMappingChange.forceActiveFocus(Qt.TabFocusReason);
                focus = false;
            }
            Material.roundedScale: Material.MediumScale

            Label {
                id: steamLabel
                wrapMode: TextEdit.Wrap
                text: qsTr("This controller is managed by Steam.\nPlease use Steam to map controller or disable Steam Input for the controller before mapping here.")
                Keys.onReturnPressed: steamControllerMappingDialog.close();
                Keys.onEscapePressed: steamControllerMappingDialog.close();
            }
        }

        Connections {
            target: Chiaki

            function onControllerMappingInProgressChanged()
            {
                if(Chiaki.controllerMappingInProgress)
                    openTimer.start();
            }

            function onControllerMappingSteamControllerSelected()
            {
                controllerMappingDialog.resetFocus = false;
                quitControllerMapping = false;
                steamControllerMappingDialog.resetMapping = controllerMappingDialog.resetMapping;
                controllerMappingDialog.close();
                steamControllerMappingDialog.open();
            }
        }
    }
}
