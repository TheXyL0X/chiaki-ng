import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

Rectangle {
    id: view
    property bool allowClose: false
    property bool cancelling: false
    property bool textVisible: true
    property bool registOnly: false
    property list<Item> restoreFocusItems
    color: Theme.bg

    // ------------------------------------------------------------ progression
    // Le moteur ne remonte pas d'avancement en octets : on derive un
    // pourcentage des etapes de la connexion PSN, puis on lisse la valeur
    // affichee pour que la barre progresse en continu. Pendant la longue
    // etape InitiatingConnection (poignee de main PSN, ~17 s) la cible
    // avance doucement de 28 a ~84 % pour que la barre ne paraisse pas
    // figuree.
    property real displayProgress: 0
    property real targetProgress: 0
    property int psnState: Chiaki.PsnConnectState.NotStarted
    property int holepunchStartTime: 0
    property real holepunchStartProgress: 0

    function progressForState(state) {
        switch (state) {
        case Chiaki.PsnConnectState.NotStarted: return 0
        case Chiaki.PsnConnectState.WaitingForInternet: return 12
        case Chiaki.PsnConnectState.RegisteringConsole: return 42
        case Chiaki.PsnConnectState.LinkingConsole: return 55
        case Chiaki.PsnConnectState.RegistrationFinished: return 72
        case Chiaki.PsnConnectState.DataConnectionStart: return 86
        case Chiaki.PsnConnectState.DataConnectionFinished: return 100
        default: return view.targetProgress
        }
    }

    StackView.onActivated: {
        view.displayProgress = 0
        view.targetProgress = view.progressForState(Chiaki.connectState)
        view.psnState = Chiaki.connectState
        view.holepunchStartTime = 0
    }

    Timer {
        id: progressTimer
        interval: 100
        repeat: true
        running: view.visible && !errorTitleLabel.visible
        onTriggered: {
            // Pendant la poignee de main PSN (InitiatingConnection) on fait
            // avancer la cible de maniere continue vers ~84 % afin que la
            // barre de progression ne reste pas bloquee a 28 % pendant
            // plusieurs secondes.
            if (view.psnState === Chiaki.PsnConnectState.InitiatingConnection
                && view.holepunchStartTime > 0) {
                var now = Date.now();
                var elapsed = now - view.holepunchStartTime;
                // Rampe sur 15 s (la poignee de main dure typiquement ~17 s).
                var ramp = Math.min(1, elapsed / 15000);
                var ramped = view.holepunchStartProgress + ramp * (84 - view.holepunchStartProgress);
                if (ramped > view.targetProgress)
                    view.targetProgress = ramped;
            }

            var diff = view.targetProgress - view.displayProgress
            if (diff <= 0.05) {
                view.displayProgress = view.targetProgress
                return
            }
            // Rattrapage rapide quand une etape est franchie, progression
            // douce ensuite jusqu'a la valeur cible de l'etape.
            view.displayProgress = Math.min(view.targetProgress,
                                            view.displayProgress + Math.max(0.12, diff * 0.06))
        }
    }

    function stop() {
        if (!allowClose)
            return;
        allowClose = false;
        cancelling = true;
        infoLabel.text = qsTr("Cancelling connection with console over PSN ...");
        Chiaki.psnCancel(false);
    }

    function grabInput(item) {
        Chiaki.window.grabInput();
        restoreFocusItems.push(Window.window.activeFocusItem);
        if (item)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    function releaseInput() {
        Chiaki.window.releaseInput();
        let item = restoreFocusItems.pop();
        if (item && item.visible)
            item.forceActiveFocus(Qt.TabFocusReason);
    }

    Keys.onEscapePressed: view.stop()

    Shortcut {
        sequence: "Ctrl+Q"
        onActivated: view.stop()
    }

    MouseArea {
        anchors.fill: parent
        enabled: view.allowClose
        acceptedButtons: Qt.RightButton
        onClicked: view.stop()
    }

    // ---------------------------------------------------------------- centre
    ColumnLayout {
        id: centerColumn
        anchors.centerIn: parent
        width: Math.min(Math.max(340, view.width * 0.5), 520)
        spacing: 20

        Label {
            id: errorTitleLabel
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: Theme.text
            font.pixelSize: 24
            font.weight: Font.DemiBold
            visible: text.length > 0
            onVisibleChanged: {
                if (visible) {
                    textVisible = false
                    view.allowClose = false
                    view.grabInput(errorTitleLabel)
                }
            }
            Keys.onReturnPressed: root.showMainView()
            Keys.onEscapePressed: root.showMainView()
        }

        Label {
            id: errorTextLabel
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: Theme.textMuted
            font.pixelSize: Theme.body
            visible: text.length > 0
        }

        // Bloc de connexion (masque des qu'une erreur est affichee)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 18
            visible: !errorTitleLabel.visible

            Label {
                id: infoLabel
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                color: Theme.text
                font.pixelSize: Theme.h2
                font.weight: Font.Medium
                opacity: textVisible ? 1.0 : 0.0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
                text: qsTr("Establishing connection with console over PSN ...")
            }

            Rectangle {
                id: progressTrack
                Layout.fillWidth: true
                Layout.preferredHeight: 8
                Layout.topMargin: 4
                radius: height / 2
                color: Theme.surfaceActive
                border.width: 1
                border.color: Theme.border

                Rectangle {
                    id: progressFill
                    anchors {
                        left: parent.left
                        top: parent.top
                        bottom: parent.bottom
                        leftMargin: 1
                        topMargin: 1
                        bottomMargin: 1
                    }
                    width: Math.max(0, (parent.width - 2) * view.displayProgress / 100)
                    radius: height / 2
                    color: Theme.accent
                    visible: width > 0
                    Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                }
            }

            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: qsTr("%1 %").arg(Math.round(view.displayProgress))
                color: Theme.textMuted
                font.pixelSize: Theme.body
                font.weight: Font.Medium
            }
        }

        Label {
            id: closeMessageLabel
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            color: Theme.textFaint
            font.pixelSize: Theme.small
            opacity: (textVisible && !cancelling) ? 1.0 : 0.0
            visible: opacity > 0
            text: {
                var typeString = registOnly ? qsTr("automatic registration") : qsTr("remote connection via PSN")
                qsTr("Press %1 to cancel %2").arg(Chiaki.controllers.length ? (root.controllerButton("circle").includes("deck") ? "B" : "Circle") : "escape or right-click").arg(typeString)
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 1500
        running: true
        onTriggered: view.allowClose = true
    }

    Timer {
        id: failTimer
        interval: 2000
        running: false
        onTriggered: root.showMainView()
    }

    Dialog {
        id: sessionPinDialog
        parent: Overlay.overlay
        x: Math.round((root.width - width) / 2)
        y: Math.round((root.height - height) / 2)
        title: qsTr("Console Login PIN")
        modal: true
        closePolicy: Popup.NoAutoClose
        standardButtons: Dialog.Ok | Dialog.Cancel
        onAboutToShow: {
            standardButton(Dialog.Ok).enabled = Qt.binding(function() {
                return pinField.acceptableInput;
            });
            textVisible = false
            view.grabInput(pinField);
        }
        onClosed: {
            textVisible = true
            view.releaseInput()
        }
        onAccepted: Chiaki.enterPin(pinField.text)
        onRejected: Chiaki.stopSession(false)
        Material.roundedScale: Material.MediumScale

        TextField {
            id: pinField
            echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
            implicitWidth: 200
            validator: RegularExpressionValidator { regularExpression: /[0-9]{4}/ }
            Keys.onReturnPressed: {
                if(sessionPinDialog.standardButton(Dialog.Ok).enabled)
                    sessionPinDialog.standardButton(Dialog.Ok).clicked()
            }
        }
    }

    Connections {
        target: Chiaki

        function onConnectStateChanged() 
        {
            var newState = Chiaki.connectState;
            view.targetProgress = view.progressForState(newState);
            view.psnState = newState;

            switch(newState)
            {
                case Chiaki.PsnConnectState.InitiatingConnection:
                    // Debut de la poignee de main PSN : la cible progresse
                    // de 28 vers ~84 % pendant l'attente (timer ci-dessus).
                    view.holepunchStartTime = Date.now();
                    view.holepunchStartProgress = 28;
                    break;
                case Chiaki.PsnConnectState.LinkingConsole:
                    infoLabel.text = registOnly ? qsTr("Registering PlayStation console with Replay ...") : qsTr("Linking Replay with PlayStation console ...")
                    view.allowClose = false
                    view.holepunchStartTime = 0
                    break
                case Chiaki.PsnConnectState.RegisteringConsole:
                    view.registOnly = true;
                    view.holepunchStartTime = 0
                    break
                case Chiaki.PsnConnectState.RegistrationFinished:
                    infoLabel.text = qsTr("Successfully registered console")
                    failTimer.restart()
                    view.holepunchStartTime = 0
                    break
                case Chiaki.PsnConnectState.DataConnectionStart:
                    infoLabel.text = qsTr("Console Linked ... Establishing data connection with console over PSN ...")
                    view.allowClose = true
                    view.holepunchStartTime = 0
                    break
                case Chiaki.PsnConnectState.DataConnectionFinished:
                    view.allowClose = false
                    view.holepunchStartTime = 0
                    break
                case Chiaki.PsnConnectState.ConnectFailed:
                    if(!cancelling)
                        infoLabel.text = qsTr("Connection over PSN failed closing ...")
                    failTimer.running = true
                    break
                case Chiaki.PsnConnectState.ConnectFailedStart:
                    if(!cancelling)
                        infoLabel.text = qsTr("PSN couldn't establish connection with PlayStation. Please try again ...")
                    failTimer.running = true
                    break
                case Chiaki.PsnConnectState.ConnectFailedConsoleUnreachable:
                    if(!cancelling)
                        infoLabel.text = qsTr("Couldn't contact PlayStation over established connection, likely unsupported network type")
                    failTimer.running = true
                    break
                case Chiaki.PsnConnectState.WaitingForInternet:
                    infoLabel.text = qsTr("Establishing Internet Connection to PSN...")
                    break
            }
        }

        function onSessionChanged() 
        {
            if (!Chiaki.session) {
                if (errorTitleLabel.text)
                    failTimer.start();
                else if(!failTimer.running)
                    root.showMainView();
            }
        }

        function onSessionError(title, text)
        {
            errorTitleLabel.text = title;
            errorTextLabel.text = text;
            closeTimer.start();
        }

        function onSessionPinDialogRequested() 
        {
            if (sessionPinDialog.opened)
                return;
            sessionPinDialog.open();
        }
    }
}
