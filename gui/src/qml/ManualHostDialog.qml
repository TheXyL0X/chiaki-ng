import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Controls.Material

import org.streetpea.chiaking

import "controls" as C

DialogView {
    id: dialog
    title: qsTr("Add Manual Console")
    buttonInToolbar: false
    buttonText: qsTr("Add")

    readonly property var registeredHostList: Chiaki.settings.registeredHosts
    readonly property string enteredAddress: hostField.text.trim()

    // Nombre de consoles appairées encore ajoutables (pas déjà dans la liste principale)
    readonly property int availableRegisteredCount: availableRegisteredHosts().length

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
        const list = registeredHostList || [];
        for (let i = 0; i < list.length; i++) {
            if (!isConsoleAlreadyListed(list[i]))
                out.push({ name: list[i].name, mac: list[i].mac, index: i });
        }
        return out;
    }

    function buildComboModel() {
        const avail = availableRegisteredHosts();
        const m = [];
        if (avail.length > 0) {
            m.push({ name: qsTr("Select an Option"), index: -1 });
            for (let i = 0; i < avail.length; i++) {
                m.push({
                    name: "%1 (%2)".arg(Chiaki.settings.streamerMode ? qsTr("hidden") : avail[i].mac).arg(avail[i].name),
                    index: avail[i].index,
                });
            }
            m.push({ name: qsTr("Register on first Connection"), index: (registeredHostList || []).length });
        } else {
            // Toutes les consoles appairées sont déjà listées : seule la nouvelle console est possible.
            m.push({ name: qsTr("Register on first Connection"), index: (registeredHostList || []).length });
        }
        return m;
    }

    function selectedRegisteredIndex() {
        const item = consoleCombo.model[consoleCombo.currentIndex];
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
        if (availableRegisteredCount > 0 && selectedRegisteredIndex() === -1)
            return qsTr("Select the console to link to this address.");
        return "";
    }

    readonly property bool canSubmit: enteredAddress.length > 0
                                      && validationMessage.length === 0
                                      && selectedRegisteredIndex() !== -1
    buttonEnabled: canSubmit

    onAccepted: {
        if (!canSubmit)
            return;
        Chiaki.addManualHost(selectedRegisteredIndex(), enteredAddress);
        close();
    }

    Item {
        ColumnLayout {
            anchors.centerIn: parent
            width: Math.min(600, parent.width - 48)
            spacing: 16

            GridLayout {
                columns: 2
                rowSpacing: 14
                columnSpacing: 16
                Layout.fillWidth: true

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Host:")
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
                }

                Label {
                    Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                    text: qsTr("Registered Consoles:")
                    color: Theme.textMuted
                    font.pixelSize: Theme.body
                    visible: dialog.availableRegisteredCount > 0
                }

                C.ComboBox {
                    id: consoleCombo
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    visible: dialog.availableRegisteredCount > 0
                    lastInFocusChain: true
                    textRole: "name"
                    model: dialog.buildComboModel()
                }
            }

            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 0
                visible: dialog.validationMessage.length > 0
                text: dialog.validationMessage
                color: Theme.danger
                font.pixelSize: Theme.small
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }

            Label {
                Layout.fillWidth: true
                visible: dialog.availableRegisteredCount === 0 && dialog.registeredHostList.length > 0 && dialog.validationMessage.length === 0
                text: qsTr("All paired consoles are already in the list. The console will be registered on first connection.")
                color: Theme.textFaint
                font.pixelSize: Theme.small
                wrapMode: Text.WordWrap
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
