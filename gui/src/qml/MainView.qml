import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

Item {
    id: consolePane
    StackView.onActivated: {
        forceActiveFocus(Qt.TabFocusReason);
        if(!Chiaki.autoConnect && !root.initialAsk && !Chiaki.window.directStream)
        {
            root.initialAsk = true;
            if(Chiaki.settings.addSteamShortcutAsk && (typeof Chiaki.createSteamShortcut === "function"))
                root.showRemindDialog(qsTr("Official Steam artwork + controller layout"), qsTr("Would you like to either create a new non-Steam game for chiaki-ng\nor update an existing non-Steam game with the official artwork and controller layout?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, click the button or press R3 from the main menu.)"), false, () => root.showSteamShortcutDialog(true));
            else if(Chiaki.settings.remotePlayAsk)
            {
                if(!Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId)
                    root.showRemindDialog(qsTr("Remote Play via PSN"), qsTr("Would you like to connect to PSN?\nThis enables:\n- Automatic registration\n- Playing outside of your home network without port forwarding?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, go to the Config section of the settings.)"), true, () => root.showPSNTokenDialog(false));
                else
                    Chiaki.settings.remotePlayAsk = false;
            }
        }
    }

    // ---------------------------------------------------------------- helpers
    // Largeur maximale du contenu : sur un ecran large, la liste ne s'etire pas
    // d'un bord a l'autre (cartes trop larges) et reste centree.
    readonly property int contentMaxWidth: 1180
    readonly property int sideMargin: Math.max(24, Math.round((width - contentMaxWidth) / 2))

    function isOnline(host) {
        if (!host)
            return false;
        if (host.duid)
            return true;
        return host.discovered && host.state !== "standby";
    }

    function isStandby(host) {
        return host && host.discovered && host.state === "standby";
    }

    function statusColor(host) {
        if (isOnline(host))
            return Theme.success;
        if (isStandby(host))
            return Theme.warning;
        return Theme.textFaint;
    }

    function statusText(host) {
        if (!host)
            return "";
        if (host.duid)
            return qsTr("REMOTE");
        if (isStandby(host))
            return qsTr("STANDBY");
        if (isOnline(host))
            return qsTr("ONLINE");
        return qsTr("OFFLINE");
    }

    function subtitle(host) {
        if (!host)
            return "";
        let parts = [];
        if (host.ps5)
            parts.push("PlayStation 5");
        else
            parts.push("PlayStation 4");
        if (host.address)
            parts.push(Chiaki.settings.streamerMode ? "•••" : host.address);
        if (host.registered)
            parts.push(qsTr("paired"));
        else if (host.duid)
            parts.push(qsTr("registration without PIN available"));
        else
            parts.push(qsTr("not paired"));
        if (host.app)
            parts.push(host.app);
        return parts.join("  ·  ");
    }

    Keys.onUpPressed: {
        if (hostsView.currentItem && hostsView.currentItem.visible) {
            hostsView.decrementCurrentIndex()
            while (!hostsView.currentItem.visible)
                hostsView.decrementCurrentIndex()
        }
    }
    Keys.onDownPressed: {
        if (hostsView.currentItem && hostsView.currentItem.visible) {
            hostsView.incrementCurrentIndex()
            while (!hostsView.currentItem.visible)
                hostsView.incrementCurrentIndex()
        }
    }
    Keys.onMenuPressed: settingsButton.clicked()
    Keys.onReturnPressed: if (hostsView.currentItem) hostsView.currentItem.connectToHost()
    Keys.onYesPressed: if (hostsView.currentItem) hostsView.currentItem.wakeUpHost()
    Keys.onNoPressed: if (hostsView.currentItem) hostsView.currentItem.deleteHost()
    Keys.onEscapePressed: root.showConfirmDialog(qsTr("Quit"), qsTr("Are you sure you want to quit?"), () => Qt.quit())
    Keys.onPressed: (event) => {
        if (event.modifiers)
            return;
        switch (event.key) {
        case Qt.Key_PageUp:
            if (hostsView.currentItem) hostsView.currentItem.setConsolePin();
            event.accepted = true;
            break;
        case Qt.Key_PageDown:
            if (Chiaki.settings.psnAuthToken) Chiaki.refreshPsnToken();
            event.accepted = true;
            break;
        case Qt.Key_F1:
            if (typeof Chiaki.createSteamShortcut === "function") root.showSteamShortcutDialog(false);
            event.accepted = true;
            break;
        case Qt.Key_F2:
            root.showManualHostDialog();
            event.accepted = true;
            break;
        }
    }

    // ---------------------------------------------------------------- fond
    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0C1421" }
            GradientStop { position: 0.45; color: Theme.bg }
        }
    }

    // ---------------------------------------------------------------- en-tete
    Item {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 84

        RowLayout {
            anchors { fill: parent; leftMargin: consolePane.sideMargin; rightMargin: consolePane.sideMargin }
            spacing: 12

            ColumnLayout {
                spacing: 0
                Label {
                    text: "Replay"
                    color: Theme.text
                    font.pixelSize: Theme.h1
                    font.weight: Font.DemiBold
                    font.letterSpacing: -0.4
                }
                Label {
                    text: "Replay  ·  " + Qt.application.version
                    color: Theme.textFaint
                    font.pixelSize: Theme.tiny
                }
            }

            Item { Layout.fillWidth: true }

            // Profil joueur PSN
            Item {
                id: psnProfile
                visible: Chiaki.settings.psnAuthToken
                Layout.alignment: Qt.AlignVCenter
                RowLayout {
                    spacing: 8
                    // Avatar placeholder (cercle avec initiale)
                    Rectangle {
                        width: 32; height: 32; radius: 16
                        color: Theme.accentSoft
                        border.width: 1
                        border.color: Theme.accent
                        Label {
                            anchors.centerIn: parent
                            text: Chiaki.settings.psnAccountId ? Chiaki.settings.psnAccountId.slice(0, 1).toUpperCase() : "?"
                            color: Theme.accent
                            font.pixelSize: Theme.small
                            font.weight: Font.DemiBold
                        }
                    }
                    Label {
                        text: Chiaki.settings.psnAccountId ? qsTr("PSN Connecté") : qsTr("Connexion PSN")
                        color: Theme.textMuted
                        font.pixelSize: Theme.small
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }

            Button {
                id: psnButton
                text: qsTr("Refresh PSN")
                flat: true
                visible: Chiaki.settings.psnAuthToken
                focusPolicy: Qt.NoFocus
                leftPadding: 14
                rightPadding: 18
                topPadding: 10
                bottomPadding: 10
                font.pixelSize: Theme.body
                onClicked: Chiaki.refreshPsnToken()
                contentItem: RowLayout {
                    spacing: 8
                    Image {
                        source: "qrc:/icons/refresh-24px.svg"
                        sourceSize: Qt.size(18, 18)
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                    }
                    Text {
                        text: psnButton.text
                        color: Theme.textMuted
                        font.pixelSize: Theme.body
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: psnButton.hovered ? Theme.surfaceHover : "transparent"
                    border.width: 1
                    border.color: psnButton.hovered ? Theme.borderStrong : Theme.border
                }
            }

            Button {
                id: updateButton
                visible: Chiaki.updater.updateAvailable && Chiaki.updater.latestTag !== Chiaki.updater.dismissedTag
                flat: true
                focusPolicy: Qt.NoFocus
                leftPadding: 14
                rightPadding: 18
                topPadding: 10
                bottomPadding: 10
                font.pixelSize: Theme.body
                text: qsTr("⬇ Update %1 available").arg(Chiaki.updater.latestVersion)
                onClicked: root.showSettingsDialog(true)
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: updateButton.hovered ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: updateButton.hovered ? Theme.accent : Theme.accent
                }
            }

            Button {
                id: addHostButton
                text: qsTr("Add Console")
                flat: true
                focusPolicy: Qt.NoFocus
                leftPadding: 14
                rightPadding: 18
                topPadding: 10
                bottomPadding: 10
                onClicked: root.showManualHostDialog()
                contentItem: RowLayout {
                    spacing: 8
                    Image {
                        source: "qrc:/icons/add-24px.svg"
                        sourceSize: Qt.size(18, 18)
                        Layout.preferredWidth: 18
                        Layout.preferredHeight: 18
                    }
                    Text {
                        text: addHostButton.text
                        color: Theme.textMuted
                        font.pixelSize: Theme.body
                        verticalAlignment: Text.AlignVCenter
                    }
                }
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: addHostButton.hovered ? Theme.surfaceHover : "transparent"
                    border.width: 1
                    border.color: addHostButton.hovered ? Theme.borderStrong : Theme.border
                }
            }

            Button {
                id: settingsButton
                flat: true
                focusPolicy: Qt.NoFocus
                implicitWidth: 44
                implicitHeight: 40
                onClicked: root.showSettingsDialog()
                icon.source: "qrc:/icons/settings-20px.svg"
                icon.width: 22
                icon.height: 22
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: settingsButton.hovered ? Theme.surfaceHover : "transparent"
                    border.width: 1
                    border.color: settingsButton.hovered ? Theme.borderStrong : Theme.border
                }
            }
        }
    }

    // ---------------------------------------------------------------- liste
    ListView {
        id: hostsView
        keyNavigationWraps: true
        anchors {
            top: header.bottom
            left: parent.left
            right: parent.right
            bottom: footer.top
            leftMargin: consolePane.sideMargin
            rightMargin: consolePane.sideMargin
        }
        spacing: 10
        clip: true
        model: Chiaki.hosts
        onCountChanged: {
            if (!hostsView.currentItem)
                hostsView.incrementCurrentIndex();
            if (!hostsView.currentItem)
                return;
            if (!hostsView.currentItem.visible) {
                for (var i = 0; i < hostsView.count; i++) {
                    hostsView.incrementCurrentIndex()
                    if (hostsView.currentItem.visible) {
                        break;
                    }
                }
            }
        }

        delegate: ItemDelegate {
            id: delegate
            visible: modelData.display
            width: hostsView.width
            height: modelData.display ? 116 : 0
            highlighted: ListView.isCurrentItem
            padding: 0
            focusPolicy: Qt.NoFocus
            onClicked: connectToHost()

            function connectToHost() {
                if (modelData.discovered)
                    Chiaki.connectToHost(index, modelData.name);
                else
                    Chiaki.connectToHost(index);
            }

            function wakeUpHost() {
                if (!modelData.discovered && !modelData.duid)
                    Chiaki.wakeUpHost(index);
            }

            function deleteHost() {
                if (modelData.manual)
                    root.showConfirmDialog(qsTr("Delete Console"), qsTr("Are you sure you want to delete this console?"), () => { Chiaki.deleteHost(index) });
                else if (modelData.discovered && !modelData.registered)
                    root.showConfirmDialog(qsTr("Hide Console"), qsTr("Are you sure you want to hide this console?") + "\n\n" + qsTr("Note: You can unhide from the Consoles section of the Settings under Hidden Consoles"), () => Chiaki.hideHost(modelData.mac, modelData.name));
            }

            function setConsolePin() {
                root.showConsolePinDialog(index);
            }

            background: Rectangle {
                radius: Theme.radius
                color: delegate.highlighted
                       ? Theme.surfaceActive
                       : (delegate.hovered ? Theme.surfaceHover : Theme.surface)
                border.width: 1
                border.color: delegate.highlighted ? Theme.accent : Theme.border

                Behavior on color { ColorAnimation { duration: 120 } }

                // Badge statut en bas à droite
                Item {
                    anchors { right: parent.right; bottom: parent.bottom; rightMargin: 14; bottomMargin: 10 }
                    visible: modelData.duid || isOnline(modelData) || isStandby(modelData)
                    RowLayout {
                        spacing: 4
                        Rectangle {
                            width: 6; height: 6; radius: 3
                            color: consolePane.statusColor(modelData)
                        }
                        Label {
                            text: consolePane.statusText(modelData)
                            color: Theme.textFaint
                            font.pixelSize: Theme.tiny
                            font.weight: Font.Medium
                        }
                    }
                }
            }

            contentItem: RowLayout {
                spacing: 18
                anchors { fill: parent; leftMargin: 18; rightMargin: 18; topMargin: 12; bottomMargin: 12 }

                // console
                Image {
                    Layout.preferredWidth: 76
                    Layout.preferredHeight: 76
                    Layout.alignment: Qt.AlignVCenter
                    fillMode: Image.PreserveAspectFit
                    sourceSize: Qt.size(width, height)
                    source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4")
                            + (modelData.state == "standby" ? "#light_standby" : "#light_on")
                }

                // nom + jeu en cours + sous-titre
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2

                    RowLayout {
                        spacing: 10
                        Label {
                            text: modelData.name ? modelData.name : qsTr("PlayStation")
                            color: Theme.text
                            font.pixelSize: Theme.h2
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Jeu en cours
                    Label {
                        text: modelData.app ? modelData.app : ""
                        color: Theme.textMuted
                        font.pixelSize: Theme.small
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                        visible: modelData.app && modelData.app.length > 0
                    }

                    Label {
                        text: consolePane.subtitle(modelData)
                        color: Theme.textFaint
                        font.pixelSize: Theme.tiny
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // actions
                RowLayout {
                    spacing: 8
                    Layout.alignment: Qt.AlignVCenter

                    Button {
                        text: qsTr("Wake")
                        flat: true
                        padding: 14
                        font.pixelSize: Theme.small
                        visible: modelData.registered && !modelData.duid && !modelData.discovered
                        focusPolicy: Qt.NoFocus
                        onClicked: delegate.wakeUpHost()
                        contentItem: Text {
                            text: parent.text
                            color: Theme.textMuted
                            font.pixelSize: Theme.small
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }
                        background: Rectangle {
                            radius: Theme.radiusSmall
                            color: parent.hovered ? Theme.surfaceHover : "transparent"
                            border.width: 1
                            border.color: parent.hovered ? Theme.borderStrong : Theme.border
                        }
                    }

                    Button {
                        text: qsTr("PIN Code")
                        flat: true
                        padding: 14
                        font.pixelSize: Theme.small
                        visible: !modelData.registered
                        focusPolicy: Qt.NoFocus
                        onClicked: delegate.setConsolePin()
                        contentItem: Text {
                            text: parent.text
                            color: Theme.textMuted
                            font.pixelSize: Theme.small
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }
                        background: Rectangle {
                            radius: Theme.radiusSmall
                            color: parent.hovered ? Theme.surfaceHover : "transparent"
                            border.width: 1
                            border.color: parent.hovered ? Theme.borderStrong : Theme.border
                        }
                    }

                    Button {
                        text: modelData.manual ? qsTr("Delete") : qsTr("Hide")
                        flat: true
                        padding: 14
                        font.pixelSize: Theme.small
                        visible: modelData.manual || (modelData.discovered && !modelData.registered)
                        focusPolicy: Qt.NoFocus
                        onClicked: delegate.deleteHost()
                        contentItem: Text {
                            text: parent.text
                            color: Theme.danger
                            font.pixelSize: Theme.small
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }
                        background: Rectangle {
                            radius: Theme.radiusSmall
                            color: parent.hovered ? "#2A1416" : "transparent"
                            border.width: 1
                            border.color: parent.hovered ? Theme.danger : Theme.border
                        }
                    }

                    Button {
                        id: playButton
                        text: !modelData.registered ? qsTr("Register") : qsTr("Play")
                        padding: 16
                        leftPadding: 26
                        rightPadding: 26
                        focusPolicy: Qt.NoFocus
                        onClicked: delegate.connectToHost()
                        contentItem: Text {
                            text: playButton.text
                            color: "#FFFFFF"
                            font.pixelSize: Theme.body
                            font.weight: Font.DemiBold
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }
                        background: Rectangle {
                            radius: Theme.radiusSmall
                            color: playButton.pressed ? Theme.accentPress
                                   : (playButton.hovered ? "#3A8AFF" : Theme.accent)
                            Behavior on color { ColorAnimation { duration: 100 } }
                        }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- vide
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 8
        visible: hostsView.count === 0
        Label {
            text: qsTr("No consoles yet")
            color: Theme.textMuted
            font.pixelSize: Theme.h2
            Layout.alignment: Qt.AlignHCenter
        }
        Label {
            text: qsTr("Turn on your PlayStation, or sign in to your PSN account in Settings.")
            color: Theme.textFaint
            font.pixelSize: Theme.small
            Layout.alignment: Qt.AlignHCenter
        }
    }

    // ---------------------------------------------------------------- pied
    Item {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 64

        RowLayout {
            anchors { fill: parent; leftMargin: consolePane.sideMargin; rightMargin: consolePane.sideMargin }
            spacing: 10

            RoundButton {
                flat: true
                checkable: true
                checked: Chiaki.discoveryEnabled
                onToggled: Chiaki.discoveryEnabled = !Chiaki.discoveryEnabled
                focusPolicy: Qt.NoFocus
                implicitWidth: 40
                implicitHeight: 40
                icon.source: "qrc:/icons/discover-" + (checked ? "" : "off-") + "24px.svg"
                icon.width: 20
                icon.height: 20
                background: Rectangle {
                    radius: 999
                    color: parent.checked ? Theme.accentSoft : Theme.surface
                    border.width: 1
                    border.color: parent.checked ? Theme.accent : Theme.border
                }
                ToolTip.visible: hovered
                ToolTip.text: qsTr("Automatic discovery")
            }

            Label {
                text: Chiaki.discoveryEnabled ? qsTr("Auto discovery on") : qsTr("Auto discovery off")
                color: Theme.textFaint
                font.pixelSize: Theme.tiny
            }

            Item { Layout.fillWidth: true }

            Label {
                text: qsTr("Enter: play  ·  △: wake  ·  □: hide  ·  Menu: settings")
                color: Theme.textFaint
                font.pixelSize: Theme.tiny
            }
        }
    }
}
