import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    id: dialog
    title: qsTr("Add Console")
    buttonInToolbar: false
    buttonText: dialog.selectedIsPaired ? qsTr("Add") : qsTr("Register")

    readonly property var registeredHostList: Chiaki.settings.registeredHosts || []
    readonly property string enteredAddress: hostField.text.trim()

    // Nombre de consoles appairées encore ajoutables (pas déjà dans la liste principale)
    readonly property int availableRegisteredCount: availableRegisteredHosts().length
    readonly property bool pairedSelectorVisible: availableRegisteredCount > 0
    readonly property bool selectedIsPaired: pairedSelectorVisible && selectedRegisteredIndex() >= 0 && selectedRegisteredIndex() < registeredHostList.length
    readonly property bool registrationRequired: !selectedIsPaired
    property bool showAdvanced: false

    // --- Détection automatique de la console à l'adresse saisie (PS5 / version PS4) ---
    readonly property bool probeSupported: typeof Chiaki.probeHost === "function"
    property string probeState: "idle" // "idle" | "probing" | "found" | "notfound"
    property var probeResult: null
    property bool manualTargetOverride: false
    property int probeSeq: 0

    readonly property int selectedTarget: {
        const item = consoleTypeCombo.model[consoleTypeCombo.currentIndex];
        return item ? item.target : 1000100;
    }

    StackView.onActivated: {
        if (Chiaki.settings.psnAccountId)
            accountId.text = Chiaki.settings.psnAccountId
        scheduleProbe()
    }

    Component.onDestruction: {
        if (probeTimer)
            probeTimer.stop()
        if (probeSupported)
            Chiaki.cancelHostProbe()
    }

    function comboIndexForTarget(target) {
        if (target === 1000100 || target === 1000000)
            return 0;
        if (target === 900)
            return 2;
        if (target === 800)
            return 3;
        return 1; // PS4 >= 8.0
    }

    function targetLabel(target) {
        switch (target) {
        case 1000100:
        case 1000000:
            return qsTr("PS5");
        case 1000:
            return qsTr("PS4 Firmware >= 8.0");
        case 900:
            return qsTr("PS4 Firmware >= 7.0, < 8.0");
        case 800:
            return qsTr("PS4 Firmware < 7.0");
        default:
            return "";
        }
    }

    function probeAddressEligible() {
        if (!probeSupported || !registrationRequired)
            return false;
        const a = enteredAddress;
        return a.length > 0 && isValidHostAddress(a) && !addressAlreadyListed(a);
    }

    function scheduleProbe() {
        if (!probeTimer)
            return;
        probeTimer.stop();
        probeSeq += 1; // ignore le résultat d'une détection précédente encore en cours
        probeState = "idle";
        probeResult = null;
        manualTargetOverride = false;
        if (!probeAddressEligible()) {
            if (probeSupported)
                Chiaki.cancelHostProbe();
            return;
        }
        probeTimer.restart();
    }

    function applyProbeResult(found, ps5, target, name, state, error, mac, systemVersion, resolvedAddress) {
        if (found) {
            probeResult = {
                found: true,
                ps5: ps5,
                target: target,
                name: name,
                state: state,
                mac: mac,
                systemVersion: systemVersion,
                address: resolvedAddress
            };
            probeState = "found";
            if (!manualTargetOverride)
                consoleTypeCombo.currentIndex = comboIndexForTarget(target);
        } else {
            probeResult = { found: false, error: error };
            probeState = "notfound";
        }
    }

    function startProbe() {
        if (!probeAddressEligible())
            return;
        const address = enteredAddress;
        probeSeq += 1;
        const seq = probeSeq;
        probeState = "probing";
        probeResult = null;
        Chiaki.probeHost(address, function(found, ps5, target, name, state, error, mac, systemVersion, resolvedAddress) {
            if (seq !== dialog.probeSeq || !dialog.probeAddressEligible())
                return;
            dialog.applyProbeResult(found, ps5, target, name, state, error, mac, systemVersion, resolvedAddress);
        });
    }

    readonly property string probeStatusText: {
        if (!probeSupported || !registrationRequired || !probeAddressEligible())
            return "";
        if (probeState === "probing")
            return qsTr("Recherche de la console…");
        if (probeState === "found" && probeResult) {
            let summary = targetLabel(probeResult.target);
            const consoleName = probeResult.name ? String(probeResult.name) : "";
            if (consoleName.length > 0) {
                if (summary.length > 0)
                    summary += " · ";
                summary += consoleName;
            }
            if (probeResult.state === "standby") {
                if (summary.length > 0)
                    summary += " ";
                summary += "(" + qsTr("en veille") + ")";
            }
            return qsTr("Console détectée : %1").arg(summary);
        }
        if (probeState === "notfound") {
            if (probeResult && probeResult.error === "resolve")
                return qsTr("Impossible de résoudre cette adresse.");
            if (probeResult && probeResult.error === "bind")
                return qsTr("Impossible d'ouvrir un socket réseau local. Vérifiez votre pare-feu et votre pile réseau.");
            return qsTr("Aucune console détectée. Vérifiez qu'elle est allumée et que la connexion à distance est activée.");
        }
        return "";
    }

    // Vrai si l'adresse saisie correspond à une console déjà présente dans la liste
    function addressAlreadyListed(address) {
        const a = address.trim().toLowerCase();
        if (!a)
            return false;
        const hosts = Chiaki.hosts;
        for (let i = 0; i < hosts.length; i++) {
            const h = hosts[i];
            if (h.display === false)
                continue;
            if (h.address && String(h.address).trim().toLowerCase() === a)
                return true;
        }
        return false;
    }

    // Vrai si la console appairée est déjà représentée dans la liste (découverte, PSN ou manuelle)
    function isConsoleAlreadyListed(reg) {
        if (!reg)
            return false;
        const regMac = (reg.mac || "").toLowerCase();
        const regName = (reg.name || "").trim().toLowerCase();
        const hosts = Chiaki.hosts;
        for (let i = 0; i < hosts.length; i++) {
            const h = hosts[i];
            if (h.display === false)
                continue;
            const hMac = (h.mac || "").toLowerCase();
            const hName = (h.name || "").trim().toLowerCase();
            if (regMac && hMac && regMac === hMac)
                return true;
            if (regName && hName && regName === hName && (h.registered || h.duid || h.discovered || h.manual))
                return true;
        }
        return false;
    }

    function availableRegisteredHosts() {
        const out = [];
        const list = registeredHostList;
        for (let i = 0; i < list.length; i++) {
            if (!isConsoleAlreadyListed(list[i]))
                out.push({ name: list[i].name, mac: list[i].mac, index: i });
        }
        return out;
    }

    function buildConsoleChoices() {
        const list = registeredHostList;
        const m = [{ name: qsTr("New console"), index: list.length }];
        const avail = availableRegisteredHosts();
        for (let i = 0; i < avail.length; i++) {
            m.push({
                name: "%1 (%2)".arg(avail[i].name).arg(Chiaki.settings.streamerMode ? qsTr("hidden") : avail[i].mac),
                index: avail[i].index,
            });
        }
        return m;
    }

    function selectedRegisteredIndex() {
        const model = consoleCombo.model;
        const item = model ? model[consoleCombo.currentIndex] : null;
        return item ? item.index : -1;
    }

    function isValidHostAddress(address) {
        const a = address.trim();
        if (!a || /\s/.test(a))
            return false;
        // IPv4
        if (/^\d{1,3}(\.\d{1,3}){3}$/.test(a)) {
            const parts = a.split(".");
            for (let i = 0; i < 4; i++) {
                const n = Number(parts[i]);
                if (n < 0 || n > 255)
                    return false;
            }
            return true;
        }
        // IPv6 entre crochets
        if (/^\[[0-9A-Fa-f:]+\]$/.test(a))
            return true;
        // Nom d'hôte
        return /^[A-Za-z0-9]([A-Za-z0-9.:-]*[A-Za-z0-9])?$/.test(a);
    }

    readonly property string validationMessage: {
        if (!enteredAddress)
            return "";
        if (!isValidHostAddress(enteredAddress))
            return qsTr("Enter a valid IP address or hostname (no spaces).");
        if (addressAlreadyListed(enteredAddress))
            return qsTr("This address is already used by a console in the list.");
        return "";
    }

    readonly property bool canSubmit: {
        if (enteredAddress.length === 0 || validationMessage.length > 0)
            return false;
        // Pendant la détection, on attend le bon type de console pour éviter un mauvais ciblage.
        if (probeSupported && probeState === "probing")
            return false;
        if (selectedIsPaired)
            return true;
        if (!pin.acceptableInput || !cpin.acceptableInput)
            return false;
        if (selectedTarget === 800)
            return onlineId.text.trim().length > 0;
        if (Chiaki.settings.psnAccountId)
            return true;
        return accountId.text.trim().length > 0;
    }
    buttonEnabled: canSubmit

    onAccepted: {
        if (!canSubmit)
            return;

        // Console déjà appairée : on ajoute simplement le lien vers son adresse.
        if (selectedIsPaired) {
            Chiaki.addManualHost(selectedRegisteredIndex(), enteredAddress);
            close();
            return;
        }

        // Nouvelle console : on crée l'entrée manuelle puis on l'enregistre aussitôt.
        Chiaki.addManualHost(registeredHostList.length, enteredAddress);

        let hostIndex = -1;
        const hosts = Chiaki.hosts;
        for (let i = 0; i < hosts.length; i++) {
            const h = hosts[i];
            if (h.manual && !h.registered && h.address
                    && String(h.address).trim().toLowerCase() === enteredAddress.toLowerCase()) {
                hostIndex = i;
                break;
            }
        }
        if (hostIndex < 0)
            return;

        // connectToHost prépare la cible d'enregistrement (regist_dialog_server) sans
        // ouvrir le dialogue d'enregistrement classique (on le fait ici, sur cette page).
        root.suppressRegistDialog = true;
        Chiaki.connectToHost(hostIndex);
        root.suppressRegistDialog = false;

        const psnId = selectedTarget === 800 ? onlineId.text.trim() : (Chiaki.settings.psnAccountId || accountId.text.trim());
        logArea.text = "";
        const registerOk = Chiaki.registerHost(enteredAddress, psnId, pin.text.trim(), cpin.text.trim(), false, selectedTarget, function(msg, ok, done) {
            if (!done) {
                logArea.text += msg + "\n";
            } else {
                logArea.text += (ok ? qsTr("Successfully registered console") : qsTr("Registration failed")) + "\n";
                logDialog.standardButtons = Dialog.Close;
            }
        });
        if (!registerOk) {
            Chiaki.deleteHost(hostIndex);
            return;
        }
        logDialog.open();
    }

    Item {
        Timer {
            id: probeTimer
            interval: 450
            repeat: false
            onTriggered: dialog.startProbe()
        }

        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(620, parent.width - 48)
            spacing: 16

            Label {
                Layout.fillWidth: true
                text: qsTr("Local connection by IP. To play remotely over PSN, no address is needed: the console appears automatically once PSN is connected.")
                color: Theme.textFaint
                font.pixelSize: Theme.small
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }

            GridLayout {
                columns: 2
                rowSpacing: 14
                columnSpacing: 16
                Layout.fillWidth: true

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Console IP address:")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                }

                C.TextField {
                    id: hostField
                    echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    firstInFocusChain: true
                    font.pixelSize: Theme.body
                    placeholderText: "192.168.1.50"
                    onTextChanged: dialog.scheduleProbe()
                }

                Label {
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    visible: dialog.probeStatusText.length > 0
                    text: dialog.probeStatusText
                    color: dialog.probeState === "found" ? Theme.success
                         : (dialog.probeState === "notfound" ? Theme.warning : Theme.textMuted)
                    font.pixelSize: Theme.small
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                }

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Registered Consoles:")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                    visible: dialog.pairedSelectorVisible
                }

                C.ComboBox {
                    id: consoleCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    visible: dialog.pairedSelectorVisible
                    textRole: "name"
                    font.pixelSize: Theme.body
                    model: dialog.buildConsoleChoices()
                }

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Remote Play PIN:")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                    visible: dialog.registrationRequired
                }

                C.TextField {
                    id: pin
                    visible: dialog.registrationRequired
                    validator: RegularExpressionValidator { regularExpression: /[0-9]{8}/ }
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    font.pixelSize: Theme.body
                    echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                }

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Console Pin [Optional]")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                    visible: dialog.registrationRequired && dialog.showAdvanced
                }

                C.TextField {
                    id: cpin
                    visible: dialog.registrationRequired && dialog.showAdvanced
                    echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                    validator: RegularExpressionValidator { regularExpression: /^$|[0-9]{4}$/ }
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    font.pixelSize: Theme.body
                }

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Console:")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                    visible: dialog.registrationRequired && dialog.showAdvanced
                }

                C.ComboBox {
                    id: consoleTypeCombo
                    visible: dialog.registrationRequired && dialog.showAdvanced
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    textRole: "name"
                    font.pixelSize: Theme.body
                    lastInFocusChain: true
                    model: [
                        { name: qsTr("PS5"), target: 1000100 },
                        { name: qsTr("PS4 Firmware >= 8.0"), target: 1000 },
                        { name: qsTr("PS4 Firmware >= 7.0, < 8.0"), target: 900 },
                        { name: qsTr("PS4 Firmware < 7.0"), target: 800 }
                    ]
                    // Choix manuel dans les options avancées : on ne l'écrase plus tant
                    // que l'adresse n'a pas changé.
                    onActivated: dialog.manualTargetOverride = true
                }

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("PSN Online-ID:")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                    visible: dialog.registrationRequired && dialog.selectedTarget === 800
                }

                C.TextField {
                    id: onlineId
                    visible: dialog.registrationRequired && dialog.selectedTarget === 800
                    echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                    placeholderText: qsTr("username, case-sensitive")
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    font.pixelSize: Theme.body
                }

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("PSN Account-ID:")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                    visible: dialog.registrationRequired && dialog.selectedTarget !== 800 && !Chiaki.settings.psnAccountId
                }

                RowLayout {
                    visible: dialog.registrationRequired && dialog.selectedTarget !== 800 && !Chiaki.settings.psnAccountId
                    Layout.fillWidth: true
                    spacing: 10

                    C.TextField {
                        id: accountId
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        echoMode: Chiaki.settings.streamerMode ? TextInput.Password : TextInput.Normal
                        placeholderText: qsTr("base64")
                        font.pixelSize: Theme.body
                    }

                    C.Button {
                        id: loginButton
                        Layout.preferredHeight: 42
                        text: qsTr("PSN Login")
                        visible: !Chiaki.settings.psnAccountId
                        onClicked: stack.push(psnLoginDialogComponent, {login: true, callback: (id) => accountId.text = id})
                    }

                    C.Button {
                        id: lookupButton
                        Layout.preferredHeight: 42
                        text: qsTr("Public Lookup")
                        visible: !Chiaki.settings.psnAccountId
                        onClicked: stack.push(psnLoginDialogComponent, {login: false, callback: (id) => accountId.text = id})
                    }
                }
            }

            Button {
                id: advancedButton
                visible: dialog.registrationRequired
                flat: true
                focusPolicy: Qt.NoFocus
                Layout.alignment: Qt.AlignHCenter
                text: (dialog.showAdvanced ? "▾ " : "▸ ") + qsTr("Advanced options")
                font.pixelSize: Theme.small
                onClicked: dialog.showAdvanced = !dialog.showAdvanced
                contentItem: Text {
                    text: advancedButton.text
                    color: advancedButton.hovered ? Theme.accent : Theme.textMuted
                    font.pixelSize: Theme.small
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Item {}
            }

            Label {
                Layout.fillWidth: true
                visible: dialog.validationMessage.length > 0
                text: dialog.validationMessage
                color: Theme.danger
                font.pixelSize: Theme.small
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
        }

        Item {
            Dialog {
                id: logDialog
                parent: Overlay.overlay
                x: Math.round((root.width - width) / 2)
                y: Math.round((root.height - height) / 2)
                title: qsTr("Register Console")
                modal: true
                closePolicy: Popup.NoAutoClose
                standardButtons: Dialog.Cancel
                Material.roundedScale: Material.MediumScale
                onOpened: logArea.forceActiveFocus(Qt.TabFocusReason)
                onClosed: dialog.close();

                Flickable {
                    id: logFlick
                    implicitWidth: 600
                    implicitHeight: 400
                    clip: true
                    contentWidth: logArea.contentWidth
                    contentHeight: logArea.contentHeight
                    flickableDirection: Flickable.AutoFlickIfNeeded
                    ScrollBar.vertical: ScrollBar {
                        id: logScrollbar
                        policy: ScrollBar.AlwaysOn
                        visible: logFlick.contentHeight > logFlick.implicitHeight
                    }

                    Label {
                        id: logArea
                        width: logFlick.width
                        wrapMode: TextEdit.Wrap
                        Keys.onReturnPressed: if (logDialog.standardButtons == Dialog.Close) logDialog.close()
                        Keys.onEscapePressed: logDialog.close()
                        Keys.onPressed: (event) => {
                            switch (event.key) {
                            case Qt.Key_Up:
                                if(logScrollbar.position > 0.001)
                                    logFlick.flick(0, 500);
                                event.accepted = true;
                                break;
                            case Qt.Key_Down:
                                if(logScrollbar.position < 1.0 - logScrollbar.size - 0.001)
                                    logFlick.flick(0, -500);
                                event.accepted = true;
                                break;
                            }
                        }
                    }
                }
            }
        }

        Component {
            id: psnLoginDialogComponent
            PSNLoginDialog { }
        }
    }
}
