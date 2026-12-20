import QtQuick
import QtQuick.Effects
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
                root.showRemindDialog(qsTr("Official Steam artwork + controller layout"), qsTr("Would you like to either create a new non-Steam game for Replay\nor update an existing non-Steam game with the official artwork and controller layout?") + "\n\n" + qsTr("(Note: If you select no now and want to do this later, click the button or press R3 from the main menu.)"), false, () => root.showSteamShortcutDialog(true));
            else if(Chiaki.settings.remotePlayAsk)
            {
                // Sans console enregistrée, on laisse l'écran d'accueil (connexion PSN / ajout
                // de console) guider l'utilisateur au lieu d'ouvrir la vue de connexion PSN.
                if(hostsView.count > 0 && (!Chiaki.settings.psnRefreshToken || !Chiaki.settings.psnAuthToken || !Chiaki.settings.psnAuthTokenExpiry || !Chiaki.settings.psnAccountId))
                    root.showPsnView();
            }
        }
        consolePane.loadCloudGames(false);
    }

    // ---------------------------------------------------------------- helpers
    // Largeur maximale du contenu : sur un ecran large, la liste ne s'etire pas
    // d'un bord a l'autre (cartes trop larges) et reste centree.
    readonly property int contentMaxWidth: 1180
    readonly property int sideMargin: Math.max(24, Math.round((width - contentMaxWidth) / 2))

    // Profil PSN réel (pseudo + avatar), récupéré via l'API PSN avec le jeton OAuth.
    property string psnOnlineId: ""
    property string psnAvatarUrl: ""
    property string psnConsoleAvailability: ""
    property bool psnProfileLoaded: false
    property var psnProfileXhr: null
    property int psnProfileAttempts: 0
    readonly property string psnProfileUrl: "https://us-prof.np.community.playstation.net/userProfile/v1/users/me/profile2?fields=npId,onlineId,accountId,avatarUrls,consoleAvailability,presences(@default,onlineStatus,lastOnlineDate)"
    // Locale PSN alignée sur la langue effective de l'interface (pas de fr-FR codé en dur).
    readonly property bool psnFrench: Chiaki.window.resolvedLanguage === "fr"
    readonly property string psnAcceptLanguage: psnFrench ? "fr-FR" : "en-US"
    readonly property string psnStoreCountry: psnFrench ? "FR" : "US"
    readonly property string psnStoreLanguage: psnFrench ? "fr" : "en"

    function loadPsnProfile() {
        var token = Chiaki.settings.psnAuthToken;
        if (!token || !Chiaki.settings.psnAccountId) {
            psnOnlineId = "";
            psnAvatarUrl = "";
            psnConsoleAvailability = "";
            psnProfileLoaded = false;
            psnProfileAttempts = 0;
            return;
        }
        if (psnProfileXhr && psnProfileXhr.readyState !== 4) {
            try { psnProfileXhr.abort(); } catch (e) {}
        }
        var xhr = new XMLHttpRequest();
        psnProfileXhr = xhr;
        xhr.open("GET", psnProfileUrl);
        xhr.setRequestHeader("Authorization", "Bearer " + token);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== 4 || psnProfileXhr !== xhr)
                return;
            if (xhr.status === 200) {
                try {
                    var doc = JSON.parse(xhr.responseText);
                    var prof = doc.profile || {};
                    psnOnlineId = prof.onlineId || "";
                    var avatar = "";
                    var urls = prof.avatarUrls || [];
                    for (var i = 0; i < urls.length; i++) {
                        if (urls[i].size === "l" && urls[i].avatarUrl) {
                            avatar = urls[i].avatarUrl;
                            break;
                        }
                    }
                    if (!avatar && urls.length > 0)
                        avatar = urls[0].avatarUrl || "";
                    if (avatar.indexOf("http://") === 0)
                        avatar = "https://" + avatar.substring(7);
                    psnAvatarUrl = avatar;
                    var avail = (prof.consoleAvailability && prof.consoleAvailability.availabilityStatus)
                            ? String(prof.consoleAvailability.availabilityStatus) : "";
                    var firstLoad = !psnProfileLoaded;
                    psnConsoleAvailability = avail;
                    psnProfileLoaded = true;
                    psnProfileAttempts = 0;
                    if (firstLoad)
                        console.log("Replay: PSN profile loaded (" + psnOnlineId + ", console=" + (avail || "?") + ")");
                } catch (e) {
                    console.log("Replay: PSN profile parse error: " + e);
                }
            } else {
                console.log("Replay: PSN profile HTTP " + xhr.status);
                if (xhr.status === 401 || xhr.status === 403)
                    Chiaki.forceRefreshPsnToken();
                // Nouvelle tentative (le jeton vient peut-être d'être rafraîchi en arrière-plan)
                if (psnProfileAttempts < 3) {
                    psnProfileAttempts++;
                    psnProfileRetryTimer.restart();
                }
            }
        };
        xhr.send();
    }

    Component.onCompleted: {
        psnProfileTimer.restart();
        cloudRefreshTimer.restart();
    }

    Connections {
        target: Chiaki.settings
        function onPsnAuthTokenChanged() {
            psnProfileAttempts = 0;
            psnProfileTimer.restart();
            cloudAttempts = 0;
            cloudLoaded = false;
            cloudRefreshTimer.restart();
        }
        function onPsnAccountIdChanged() {
            psnProfileAttempts = 0;
            psnProfileTimer.restart();
            cloudAttempts = 0;
            cloudLoaded = false;
            cloudRefreshTimer.restart();
        }
    }

    Timer {
        id: psnProfileTimer
        interval: 150
        repeat: false
        onTriggered: consolePane.loadPsnProfile()
    }

    Timer {
        id: psnProfileRetryTimer
        interval: 2500
        repeat: false
        onTriggered: consolePane.loadPsnProfile()
    }

    // ---------------------------------------------------------------- jeux (PSN)
    // Inventaire des jeux installés par console, via l'API cloud PSN
    // (cloudAssistedNavigation : mêmes endpoints que l'app PlayStation / holepunch.c).
    readonly property string cloudClientsUrl: "https://web.np.playstation.com/api/cloudAssistedNavigation/v2/users/me/clients?platform=PS5&includeFields=device,systemData&limit=10&offset=0"
    readonly property string cloudCommandsUrl: "https://web.np.playstation.com/api/cloudAssistedNavigation/v2/users/me/commands"
    property var cloudConsoles: []
    property bool cloudLoaded: false
    property bool cloudLoading: false
    property int cloudAttempts: 0
    property int cloudRevision: 0
    property double cloudLastFetchMs: 0
    property var cloudXhr: null
    // Cartes console repliées (clé = hostKey) ; par défaut tout est déroulé
    property var collapsedHosts: ({})

    function isGamesCollapsed(key) {
        return !!(collapsedHosts && collapsedHosts[key]);
    }

    function setGamesCollapsed(key, collapsed) {
        if (!key)
            return;
        var copy = {};
        for (var k in collapsedHosts)
            copy[k] = collapsedHosts[k];
        if (collapsed)
            copy[key] = true;
        else
            delete copy[key];
        collapsedHosts = copy;
    }

    function toggleGames(key) {
        setGamesCollapsed(key, !isGamesCollapsed(key));
    }

    // État de lancement de jeu (un seul à la fois, toutes consoles confondues)
    property bool launchBusy: false
    property string launchKey: ""
    property string launchStage: ""
    property string launchErrorKey: ""
    property string launchErrorText: ""
    property var launchPending: null
    property bool launchPollInFlight: false

    function loadCloudGames(force) {
        var token = Chiaki.settings.psnAuthToken;
        if (!token) {
            cloudConsoles = [];
            cloudLoaded = false;
            cloudLoading = false;
            cloudRevision++;
            return;
        }
        if (cloudLoading)
            return;
        if (!force && cloudLoaded && (Date.now() - cloudLastFetchMs) < 120000)
            return;
        cloudLoading = true;
        if (cloudXhr) {
            try { cloudXhr.abort(); } catch (e) {}
        }
        var xhr = new XMLHttpRequest();
        cloudXhr = xhr;
        xhr.open("GET", cloudClientsUrl);
        xhr.setRequestHeader("Authorization", "Bearer " + token);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.setRequestHeader("Accept-Language", psnAcceptLanguage);
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== 4 || cloudXhr !== xhr)
                return;
            cloudXhr = null;
            cloudLoading = false;
            if (xhr.status === 200) {
                try {
                    parseCloudConsoles(xhr.responseText);
                    cloudLoaded = true;
                    cloudLastFetchMs = Date.now();
                    cloudAttempts = 0;
                    cloudRevision++;
                    console.log("Replay: PSN cloud consoles loaded (" + cloudConsoles.length + ", games=" + countCloudGames() + ")");
                } catch (e) {
                    console.log("Replay: PSN cloud parse error: " + e);
                    cloudRevision++;
                    if (cloudAttempts < 2) {
                        cloudAttempts++;
                        cloudRetryTimer.restart();
                    }
                }
            } else {
                console.log("Replay: PSN cloud HTTP " + xhr.status);
                cloudRevision++;
                if (xhr.status === 401 || xhr.status === 403)
                    Chiaki.forceRefreshPsnToken();
                if (cloudAttempts < 2) {
                    cloudAttempts++;
                    cloudRetryTimer.restart();
                }
            }
        };
        xhr.send();
    }

    function parseCloudConsoles(text) {
        var doc = JSON.parse(text);
        var arr = (doc && doc.clients) ? doc.clients : [];
        var out = [];
        for (var i = 0; i < arr.length; i++) {
            var c = arr[i];
            if (!c || !c.duid)
                continue;
            var st = c.systemData || {};
            var titles = (st.installedTitles && st.installedTitles.titles) ? st.installedTitles.titles : [];
            var games = [];
            var seen = {};
            for (var j = 0; j < titles.length; j++) {
                var t = titles[j];
                if (!t || t.displayLocationSpace !== "game" || !t.titleId)
                    continue;
                if (seen[t.titleId])
                    continue;
                seen[t.titleId] = true;
                var ms = Date.parse(t.lastAccessDateTime || "");
                if (isNaN(ms))
                    ms = 0;
                var np = t.npTitleId || (t.titleId + "_00");
                var covers = consolePane.coverUrlsFor(np);
                games.push({
                    titleId: t.titleId,
                    npTitleId: np,
                    name: t.comment || t.titleId,
                    conceptId: t.conceptId || "",
                    platform: t.psPlatform || "",
                    size: t.size || 0,
                    lastAccess: t.lastAccessDateTime || "",
                    lastAccessMs: ms,
                    coverUrl: covers.length > 0 ? covers[0] : "",
                    coverFallbackUrls: covers.slice(1)
                });
            }
            games.sort(function(a, b) { return b.lastAccessMs - a.lastAccessMs; });
            // Dernière synchronisation connue de la console avec PSN = dernière fois vue en ligne
            var seenCandidates = [
                c.updatedDateTime,
                c.device ? c.device.updatedDateTime : "",
                st.updatedDateTime,
                (st.installedTitles ? st.installedTitles.updatedDateTime : ""),
                (st.storage ? st.storage.updatedDateTime : "")
            ];
            var lastSeenMs = 0;
            for (var s = 0; s < seenCandidates.length; s++) {
                var sm = Date.parse(seenCandidates[s] || "");
                if (!isNaN(sm) && sm > lastSeenMs)
                    lastSeenMs = sm;
            }
            out.push({
                duid: c.duid,
                name: (c.device && c.device.name) ? c.device.name : "",
                platform: c.platform || "PS5",
                lastSeenMs: lastSeenMs,
                games: games
            });
        }
        cloudConsoles = out;
    }

    function countCloudGames() {
        var list = cloudConsoles || [];
        var n = 0;
        for (var i = 0; i < list.length; i++)
            n += (list[i].games ? list[i].games.length : 0);
        return n;
    }

    // Pochettes du jeu via l'API publique du PlayStation Store (même visuel que la
    // fiche produit). Le catalogue du Store dépend de la région : on renvoie plusieurs
    // URLs (région de l'interface d'abord, puis les autres) et GameCover les essaie
    // dans l'ordre. Si aucune ne répond, il bascule sur l'artwork officiel du concept.
    function coverUrlWithLocale(npTitleId, country, language) {
        var id = npTitleId || "";
        if (id.length === 0)
            return "";
        if (id.indexOf("_") < 0)
            id += "_00";
        return "https://store.playstation.com/store/api/chihiro/00_09_000/titlecontainer/"
                + country + "/" + language + "/999/"
                + encodeURIComponent(id) + "/image?w=300&h=300";
    }
    function coverUrlsFor(npTitleId) {
        if (!npTitleId)
            return [];
        var regions = psnFrench
                ? [["FR", "fr"], ["US", "en"], ["GB", "en"], ["DE", "de"], ["JP", "ja"]]
                : [["US", "en"], ["FR", "fr"], ["GB", "en"], ["DE", "de"], ["JP", "ja"]];
        var out = [];
        for (var i = 0; i < regions.length; i++) {
            var u = coverUrlWithLocale(npTitleId, regions[i][0], regions[i][1]);
            if (u.length > 0)
                out.push(u);
        }
        return out;
    }

    function cloudConsoleForHost(host) {
        var rev = cloudRevision;
        if (!host)
            return null;
        var list = cloudConsoles || [];
        if (host.duid) {
            for (var i = 0; i < list.length; i++) {
                if (list[i].duid === host.duid)
                    return list[i];
            }
        }
        if (host.name) {
            for (var j = 0; j < list.length; j++) {
                if (list[j].name && list[j].name === host.name)
                    return list[j];
            }
        }
        return null;
    }

    function hostKeyOf(host) {
        if (!host)
            return "";
        if (host.mac)
            return "mac:" + host.mac;
        if (host.duid)
            return "duid:" + host.duid;
        return "name:" + (host.name || "");
    }

    function runningTitleId(host) {
        if (!host || !host.discovered || host.state !== "active" || !host.titleId)
            return "";
        return String(host.titleId).split("_")[0];
    }

    function gamesForHost(host) {
        var rev = cloudRevision;
        if (!host || !host.ps5 || !host.registered)
            return [];
        var cc = cloudConsoleForHost(host);
        if (!cc)
            return [];
        var games = cc.games.slice();
        // Jeu lancé sur la console (découverte locale) absent de l'inventaire cloud
        var run = runningTitleId(host);
        if (run && host.app) {
            var found = false;
            for (var i = 0; i < games.length; i++) {
                if (games[i].titleId === run) {
                    found = true;
                    break;
                }
            }
            if (!found) {
                var runNp = host.titleId || (run + "_00");
                var runCovers = consolePane.coverUrlsFor(runNp);
                games.unshift({
                    titleId: run,
                    npTitleId: runNp,
                    name: host.app,
                    conceptId: "",
                    platform: "PS5",
                    size: 0,
                    lastAccess: "",
                    lastAccessMs: Date.now(),
                    coverUrl: runCovers.length > 0 ? runCovers[0] : "",
                    coverFallbackUrls: runCovers.slice(1)
                });
            }
        }
        return games;
    }

    function featuredForHost(host, games) {
        if (!games || games.length === 0)
            return null;
        var run = runningTitleId(host);
        if (run) {
            for (var i = 0; i < games.length; i++) {
                if (games[i].titleId === run)
                    return { game: games[i], running: true };
            }
        }
        return { game: games[0], running: false };
    }

    function otherGamesForHost(games, featured) {
        if (!games)
            return [];
        if (!featured)
            return games;
        var out = [];
        for (var i = 0; i < games.length; i++) {
            if (games[i].titleId !== featured.game.titleId)
                out.push(games[i]);
        }
        return out;
    }

    function gameInitials(name) {
        if (!name)
            return "?";
        var words = String(name).replace(/[\u2122\u00ae\u00a9]/g, "").trim().split(/\s+/);
        if (words.length >= 2 && words[0].length > 0 && words[1].length > 0)
            return (words[0].charAt(0) + words[1].charAt(0)).toUpperCase();
        return words[0].slice(0, 2).toUpperCase();
    }

    function formatGameSize(bytes) {
        if (!bytes || bytes <= 0)
            return "";
        var gb = bytes / 1073741824;
        var txt = gb.toLocaleString(Qt.locale(), "f", gb >= 10 ? 0 : 1);
        return txt + " " + qsTr("Go");
    }

    function formatLastPlayed(ms) {
        if (!ms)
            return "";
        var now = new Date();
        var d = new Date(ms);
        var dayNow = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime();
        var dayThen = new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
        var days = Math.round((dayNow - dayThen) / 86400000);
        if (days <= 0)
            return qsTr("aujourd'hui");
        if (days === 1)
            return qsTr("hier");
        if (days < 7)
            return qsTr("il y a %1 jours").arg(days);
        return ("0" + d.getDate()).slice(-2) + "/" + ("0" + (d.getMonth() + 1)).slice(-2) + "/" + d.getFullYear();
    }

    function gameInfoText(game, running) {
        if (!game)
            return "";
        var parts = [];
        if (running) {
            parts.push(qsTr("Joué en ce moment"));
        } else {
            var when = formatLastPlayed(game.lastAccessMs);
            if (when.length > 0)
                parts.push(qsTr("Dernière partie : %1").arg(when));
        }
        var size = formatGameSize(game.size);
        if (size.length > 0)
            parts.push(size);
        return parts.join(" · ");
    }

    function showLaunchError(key, text) {
        launchErrorKey = key;
        launchErrorText = text;
        launchErrorTimer.restart();
    }

    function launchStageText() {
        if (launchStage === "waking")
            return qsTr("Réveil de la console…");
        if (launchStage === "connecting")
            return qsTr("Connexion…");
        return qsTr("Lancement…");
    }

    function clearLaunchPending() {
        launchPollTimer.stop();
        launchTimeoutTimer.stop();
        launchBusy = false;
        launchKey = "";
        launchStage = "";
        launchPending = null;
        launchPollInFlight = false;
    }

    function failLaunch(text) {
        var key = launchKey;
        clearLaunchPending();
        showLaunchError(key, text);
        console.log("Replay: launch failed: " + text);
    }

    function launchGame(host, game) {
        if (!host || !game || !game.titleId || launchBusy)
            return;
        var key = hostKeyOf(host) + "|" + game.titleId;
        if (!host.ps5) {
            showLaunchError(key, qsTr("Le lancement des jeux n'est disponible que sur PS5."));
            return;
        }
        if (!Chiaki.settings.psnAuthToken) {
            showLaunchError(key, qsTr("Connexion PSN requise pour lancer un jeu."));
            return;
        }
        var cc = cloudConsoleForHost(host);
        if (!cc || !cc.duid) {
            showLaunchError(key, qsTr("Console introuvable sur votre compte PSN."));
            return;
        }
        launchBusy = true;
        launchKey = key;
        launchStage = "sending";
        launchErrorKey = "";
        launchErrorText = "";
        launchErrorTimer.stop();
        launchPollInFlight = false;
        launchPending = { host: host, game: game, duid: cc.duid, commandId: "" };
        var payload = JSON.stringify({
            commandDetail: {
                platform: "PS5",
                duid: cc.duid,
                commandType: "launchTitle",
                parameters: { titleIds: [ game.titleId ] }
            }
        });
        var xhr = new XMLHttpRequest();
        xhr.open("POST", cloudCommandsUrl);
        xhr.setRequestHeader("Authorization", "Bearer " + Chiaki.settings.psnAuthToken);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.setRequestHeader("Accept-Language", psnAcceptLanguage);
        xhr.setRequestHeader("Content-Type", "application/json");
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== 4 || launchKey !== key || !launchPending)
                return;
            if (xhr.status >= 200 && xhr.status < 300) {
                var id = "";
                try {
                    var doc = JSON.parse(xhr.responseText);
                    id = doc.commandId || doc.commandID || "";
                } catch (e) {}
                if (id.length > 0) {
                    launchPending.commandId = id;
                    launchStage = "waiting";
                    launchTimeoutTimer.restart();
                    launchPollTimer.restart();
                    pollLaunchCommand();
                } else {
                    failLaunch(qsTr("Réponse inattendue de PSN."));
                }
            } else if (xhr.status === 401 || xhr.status === 403) {
                Chiaki.forceRefreshPsnToken();
                failLaunch(qsTr("Session PSN expirée. Reconnectez-vous dans les réglages."));
            } else if (xhr.status === 0) {
                failLaunch(qsTr("Aucune réponse réseau de PSN."));
            } else {
                failLaunch(qsTr("Impossible de lancer le jeu (HTTP %1).").arg(xhr.status));
            }
        };
        launchTimeoutTimer.restart();
        xhr.send(payload);
        console.log("Replay: launchTitle " + game.titleId + " -> " + cc.duid);
    }

    function pollLaunchCommand() {
        if (!launchPending || !launchPending.commandId || launchPollInFlight)
            return;
        launchPollInFlight = true;
        var key = launchKey;
        var commandId = launchPending.commandId;
        var url = cloudCommandsUrl + "?platform=PS5&commandIds=" + encodeURIComponent(commandId)
                + "&commandStatus=executing%2Ccompleted&includeFields=actions%2CcommandDetail";
        var xhr = new XMLHttpRequest();
        xhr.open("GET", url);
        xhr.setRequestHeader("Authorization", "Bearer " + Chiaki.settings.psnAuthToken);
        xhr.setRequestHeader("Accept", "application/json");
        xhr.setRequestHeader("Accept-Language", psnAcceptLanguage);
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== 4)
                return;
            launchPollInFlight = false;
            if (launchKey !== key || !launchPending)
                return;
            if (xhr.status < 200 || xhr.status >= 300) {
                if (xhr.status === 401 || xhr.status === 403) {
                    Chiaki.forceRefreshPsnToken();
                    failLaunch(qsTr("Session PSN expirée. Reconnectez-vous dans les réglages."));
                }
                return;
            }
            var cmd = null;
            try {
                var doc = JSON.parse(xhr.responseText);
                var cmds = (doc && doc.commands) ? doc.commands : [];
                for (var i = 0; i < cmds.length; i++) {
                    if (cmds[i].commandId === commandId) {
                        cmd = cmds[i];
                        break;
                    }
                }
                if (!cmd && cmds.length > 0)
                    cmd = cmds[0];
            } catch (e) {}
            if (!cmd)
                return;
            var status = cmd.commandStatus || "";
            // Console en veille : le réveil via le cloud est en cours
            var acts = cmd.actions || [];
            for (var a = 0; a < acts.length; a++) {
                var act = (acts[a] && acts[a].action) ? acts[a].action : null;
                if (act && act.actionType === "wakeup" && act.actionState === "processing")
                    launchStage = "waking";
            }
            if (status === "completed" || status === "failed" || status === "error") {
                var result = String(cmd.commandResult || "").toLowerCase();
                var ok = status === "completed" && (result === "" || result === "n/a" || result === "success"
                        || result === "succeeded" || result === "ok" || result === "completed");
                if (ok) {
                    var p = launchPending;
                    clearLaunchPending();
                    console.log("Replay: launchTitle completed, connecting to console");
                    connectHostByInfo(p.host, key);
                } else {
                    failLaunch(qsTr("Console injoignable : impossible de démarrer le jeu."));
                }
            }
        };
        xhr.send();
    }

    function findHostIndex(host) {
        var list = Chiaki.hosts || [];
        var fallback = -1;
        for (var i = 0; i < list.length; i++) {
            var h = list[i];
            if (!h || !h.display)
                continue;
            if (host.mac && h.mac && h.mac === host.mac)
                return i;
            if (host.duid && h.duid && h.duid === host.duid)
                return i;
            if (fallback < 0 && h.name === host.name && !!h.discovered === !!host.discovered
                    && !!h.registered === !!host.registered)
                fallback = i;
        }
        return fallback;
    }

    function connectHostByInfo(host, key) {
        var idx = findHostIndex(host);
        var list = Chiaki.hosts || [];
        if (idx < 0 || !list[idx]) {
            showLaunchError(key, qsTr("Console introuvable dans la liste."));
            return;
        }
        var h = list[idx];
        if (h.discovered)
            Chiaki.connectToHost(idx, h.name);
        else
            Chiaki.connectToHost(idx);
    }

    Timer {
        id: cloudRefreshTimer
        interval: 250
        repeat: false
        onTriggered: consolePane.loadCloudGames(false)
    }

    Timer {
        id: cloudRetryTimer
        interval: 3000
        repeat: false
        onTriggered: consolePane.loadCloudGames(true)
    }

    Timer {
        id: launchPollTimer
        interval: 1500
        repeat: true
        onTriggered: consolePane.pollLaunchCommand()
    }

    Timer {
        id: launchTimeoutTimer
        interval: 90000
        repeat: false
        onTriggered: {
            if (consolePane.launchBusy)
                consolePane.failLaunch(qsTr("Délai dépassé. Vérifiez que la console est allumée ou en veille."));
        }
    }

    // Rafraîchit périodiquement la présence (en ligne / hors ligne) et l'inventaire cloud.
    // Mis en pause pendant une session de streaming pour ne pas ajouter de trafic réseau/CPU.
    Timer {
        id: presenceRefreshTimer
        interval: 120000
        repeat: true
        running: !!Chiaki.settings.psnAuthToken && !(Chiaki.session && Chiaki.session.connected)
        onTriggered: {
            consolePane.loadCloudGames(true);
            consolePane.loadPsnProfile();
        }
    }

    Timer {
        id: launchErrorTimer
        interval: 12000
        repeat: false
        onTriggered: {
            consolePane.launchErrorKey = "";
            consolePane.launchErrorText = "";
        }
    }

    // Disponibilité remontée par PSN (consoleAvailability) : "offline" = hors ligne,
    // toute autre valeur (ex. "available") = joignable ; "standby" = veille.
    function psnConsoleOnline() {
        return psnProfileLoaded && psnConsoleAvailability.length > 0
                && psnConsoleAvailability !== "offline"
                && psnConsoleAvailability.toLowerCase().indexOf("standby") < 0;
    }

    function psnConsoleStandby() {
        return psnProfileLoaded && psnConsoleAvailability.toLowerCase().indexOf("standby") >= 0;
    }

    function consoleCloudOnline(host) {
        return !!cloudConsoleForHost(host) && psnConsoleOnline();
    }

    function isOnline(host) {
        if (!host)
            return false;
        if (host.discovered)
            return host.state === "active";
        return consoleCloudOnline(host);
    }

    function isStandby(host) {
        if (!host)
            return false;
        if (host.discovered)
            return host.state === "standby";
        return !!cloudConsoleForHost(host) && psnConsoleStandby();
    }

    function lastSeenForHost(host) {
        var cc = cloudConsoleForHost(host);
        if (!cc || !cc.lastSeenMs)
            return 0;
        // Si la console est en ligne, la dernière synchro est maintenant
        if (isOnline(host))
            return 0;
        return cc.lastSeenMs;
    }

    function formatLastSeen(ms) {
        if (!ms)
            return "";
        var now = new Date();
        var d = new Date(ms);
        var hh = ("0" + d.getHours()).slice(-2) + ":" + ("0" + d.getMinutes()).slice(-2);
        // Différence de jours calendaires en UTC : insensible aux changements d'heure.
        var dayNow = Date.UTC(now.getFullYear(), now.getMonth(), now.getDate());
        var dayThen = Date.UTC(d.getFullYear(), d.getMonth(), d.getDate());
        var days = Math.round((dayNow - dayThen) / 86400000);
        if (days <= 0)
            return qsTr("aujourd'hui à %1").arg(hh);
        if (days === 1)
            return qsTr("hier à %1").arg(hh);
        if (days < 7)
            return qsTr("il y a %1 jours").arg(days);
        return ("0" + d.getDate()).slice(-2) + "/" + ("0" + (d.getMonth() + 1)).slice(-2) + "/" + d.getFullYear();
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
        if (isOnline(host))
            return qsTr("EN LIGNE");
        if (isStandby(host))
            return qsTr("EN VEILLE");
        var seen = lastSeenForHost(host);
        if (seen > 0)
            return qsTr("HORS LIGNE · VU %1").arg(formatLastSeen(seen).toUpperCase());
        return qsTr("HORS LIGNE");
    }

    function subtitle(host) {
        if (!host)
            return "";
        let parts = [];
        let typeLabel = host.ps5 ? "PlayStation 5" : "PlayStation 4";
        parts.push(typeLabel);
        // Evite "PlayStation 5 · PlayStation 5 ..." quand l'adresse vaut le type
        if (host.address && host.address !== typeLabel)
            parts.push(Chiaki.settings.streamerMode ? "•••" : host.address);
        if (host.registered)
            parts.push(qsTr("appairé"));
        else if (host.duid)
            parts.push(qsTr("enregistrement sans PIN disponible"));
        else
            parts.push(qsTr("non appairé"));
        return parts.join(" · ");
    }

    // ---------------------------------------------------------------- en-tete
    Item {
        id: header
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: 72

        RowLayout {
            anchors { fill: parent; leftMargin: consolePane.sideMargin; rightMargin: consolePane.sideMargin }
            spacing: 16

            // Titre
            ColumnLayout {
                spacing: 2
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

            // Espace flexible
            Item { Layout.fillWidth: true }

            // Profil PSN (à droite, avant les boutons)
            RowLayout {
                id: psnProfile
                visible: Chiaki.settings.psnAuthToken
                Layout.alignment: Qt.AlignVCenter
                spacing: 10

                // Avatar PSN (image réelle, masquée en cercle ; repli sur l'initiale)
                Item {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36

                    Rectangle {
                        anchors.fill: parent
                        radius: 18
                        color: Theme.accentSoft
                        border.width: 1
                        border.color: Theme.accent
                        visible: avatarImage.status !== Image.Ready
                        Label {
                            anchors.centerIn: parent
                            // Pas de chiffre mystère : initiale du pseudo une fois le profil chargé
                            text: consolePane.psnOnlineId ? consolePane.psnOnlineId.slice(0, 1).toUpperCase() : ""
                            color: Theme.accent
                            font.pixelSize: Theme.body
                            font.weight: Font.DemiBold
                        }
                    }

                    Image {
                        id: avatarImage
                        anchors.fill: parent
                        source: consolePane.psnAvatarUrl
                        sourceSize: Qt.size(72, 72)
                        fillMode: Image.PreserveAspectCrop
                        smooth: true
                        visible: status === Image.Ready
                        layer.enabled: visible
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: avatarMask
                        }
                    }

                    Rectangle {
                        id: avatarMask
                        anchors.fill: parent
                        radius: 18
                        color: "white"
                        visible: false
                        layer.enabled: true
                    }
                }
                Label {
                    id: psnProfileLabel
                    Layout.alignment: Qt.AlignVCenter
                    text: consolePane.psnOnlineId ? consolePane.psnOnlineId : qsTr("PSN connecté")
                    color: Theme.text
                    font.pixelSize: Theme.small
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            // Boutons header
            RowLayout {
                spacing: 8
                Layout.alignment: Qt.AlignVCenter

                Button {
                    id: psnButton
                    text: qsTr("Refresh PSN")
                    flat: true
                    visible: Chiaki.settings.psnAuthToken
                    focusPolicy: Qt.NoFocus
                    hoverEnabled: true
                    leftPadding: 14
                    rightPadding: 18
                    topPadding: 8
                    bottomPadding: 8
                    font.pixelSize: Theme.body
                    onClicked: {
                        Chiaki.forceRefreshPsnToken();
                        consolePane.loadPsnProfile();
                        consolePane.loadCloudGames(true);
                    }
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
                    topPadding: 8
                    bottomPadding: 8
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
                    hoverEnabled: true
                    leftPadding: 14
                    rightPadding: 18
                    topPadding: 8
                    bottomPadding: 8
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
        spacing: 12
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
            height: modelData.display ? Math.max(108, Math.ceil(tileContent.implicitHeight) + 20) : 0
            highlighted: ListView.isCurrentItem
            padding: 0
            focusPolicy: Qt.NoFocus

            readonly property string hostKey: consolePane.hostKeyOf(modelData)
            readonly property var launchGames: modelData.display ? consolePane.gamesForHost(modelData) : []
            readonly property var featuredInfo: consolePane.featuredForHost(modelData, launchGames)
            readonly property var otherGames: consolePane.otherGamesForHost(launchGames, featuredInfo)
            readonly property bool hasHostError: hostKey.length > 0 && consolePane.launchErrorKey.indexOf(hostKey + "|") === 0
            readonly property bool hasOtherError: hasHostError && (!featuredInfo || consolePane.launchErrorKey !== (hostKey + "|" + featuredInfo.game.titleId))
            readonly property bool gamesExpanded: !consolePane.collapsedHosts[hostKey]

            function isGameLaunching(game) {
                return !!game && consolePane.launchBusy && consolePane.launchKey === (hostKey + "|" + game.titleId);
            }
            function isGameLaunchError(game) {
                return !!game && consolePane.launchErrorKey !== "" && consolePane.launchErrorKey === (hostKey + "|" + game.titleId);
            }
            function startGame(game) {
                if (consolePane.launchBusy || !game)
                    return;
                consolePane.launchGame(modelData, game);
            }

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
            }

            contentItem: Item {
                ColumnLayout {
                    id: tileContent
                    anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 16; rightMargin: 16; topMargin: 10 }
                    spacing: 0

                    // ---------------------------------------------------- ligne du haut : console + actions
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 88
                        spacing: 16

                        // Console icon (gauche)
                        Image {
                            id: consoleIcon
                            Layout.preferredWidth: 72
                            Layout.preferredHeight: 72
                            Layout.alignment: Qt.AlignVCenter
                            fillMode: Image.PreserveAspectFit
                            sourceSize: Qt.size(width, height)
                            source: "image://svg/console-ps" + (modelData.ps5 ? "5" : "4")
                                    + (modelData.state == "standby" ? "#light_standby" : "#light_on")
                        }

                        // Infos centrale (nom, jeu, sous-titre) - s'étend
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 3

                            // Nom console
                            Label {
                                text: modelData.name ? modelData.name : qsTr("PlayStation")
                                color: Theme.text
                                font.pixelSize: Theme.h2
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            // Jeu en cours
                            Label {
                                text: modelData.app ? modelData.app : ""
                                color: Theme.textMuted
                                font.pixelSize: Theme.small
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                                visible: !!modelData.app && modelData.app.length > 0
                            }

                            // Sous-titre (PS4/PS5, IP, statut appairé)
                            Label {
                                text: consolePane.subtitle(modelData)
                                color: Theme.textFaint
                                font.pixelSize: Theme.tiny
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            // Badge statut (sous le sous-titre, dans le flux)
                            RowLayout {
                                Layout.alignment: Qt.AlignLeft
                                Layout.topMargin: 2
                                spacing: 5
                                Rectangle {
                                    Layout.preferredWidth: 7
                                    Layout.preferredHeight: 7
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 3.5
                                    color: consolePane.statusColor(modelData)
                                }
                                Label {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: consolePane.statusText(modelData)
                                    color: Theme.textFaint
                                    font.pixelSize: Theme.tiny
                                    font.weight: Font.Medium
                                }
                            }
                        }

                        // Actions (droite) - responsive
                        RowLayout {
                            id: actionsRow
                            spacing: 8
                            Layout.alignment: Qt.AlignVCenter
                            Layout.minimumWidth: 0

                            Button {
                                text: qsTr("Wake")
                                flat: true
                                padding: 12
                                font.pixelSize: Theme.small
                                visible: modelData.registered && !modelData.duid && !modelData.discovered
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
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
                                padding: 12
                                font.pixelSize: Theme.small
                                visible: !modelData.registered
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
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
                                padding: 12
                                font.pixelSize: Theme.small
                                visible: modelData.manual || (modelData.discovered && !modelData.registered)
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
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
                                padding: 14
                                leftPadding: 22
                                rightPadding: 22
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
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
                                    color: playButton.pressed ? Theme.accentPress : Theme.accent
                                    border.width: 1
                                    border.color: playButton.hovered ? "#FFFFFF" : "transparent"
                                    Behavior on border.color { ColorAnimation { duration: 120 } }
                                }
                                HoverHandler {
                                    cursorShape: Qt.PointingHandCursor
                                }
                            }
                        }
                    }

                    // ---------------------------------------------------- section jeux (PS5 appairée, inventaire PSN)
                    ColumnLayout {
                        id: gamesSection
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        spacing: 12
                        visible: delegate.launchGames.length > 0 && !!delegate.featuredInfo

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.border
                        }

                        // --- En-tête de section : compteur + bouton réduire/développer
                        RowLayout {
                            visible: delegate.otherGames.length > 0
                            Layout.fillWidth: true
                            spacing: 8
                            Label {
                                Layout.alignment: Qt.AlignVCenter
                                text: qsTr("Autres jeux (%1)").arg(delegate.otherGames.length)
                                color: Theme.textMuted
                                font.pixelSize: Theme.small
                                font.weight: Font.DemiBold
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                id: gamesToggleButton
                                padding: 14
                                leftPadding: 14
                                rightPadding: 16
                                topPadding: 9
                                bottomPadding: 9
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
                                enabled: !consolePane.launchBusy
                                opacity: enabled ? 1.0 : 0.5
                                onClicked: consolePane.toggleGames(delegate.hostKey)
                                contentItem: RowLayout {
                                    spacing: 7
                                    Label {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: delegate.gamesExpanded ? "▴" : "▾"
                                        color: Theme.accent
                                        font.pixelSize: Theme.small
                                    }
                                    Label {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: delegate.gamesExpanded ? qsTr("Réduire") : qsTr("Développer")
                                        color: Theme.text
                                        font.pixelSize: Theme.small
                                        font.weight: Font.DemiBold
                                    }
                                }
                                background: Rectangle {
                                    radius: Theme.radiusSmall
                                    color: gamesToggleButton.hovered ? Theme.surfaceActive : Theme.surfaceHover
                                    border.width: 1
                                    border.color: gamesToggleButton.hovered ? Theme.accent : Theme.borderStrong
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }
                                }
                                HoverHandler {
                                    cursorShape: gamesToggleButton.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                }
                            }
                        }

                        // --- Corps repliable : jeu en cours / dernier jeu + grille
                        ColumnLayout {
                            id: gamesBody
                            visible: delegate.gamesExpanded
                            Layout.fillWidth: true
                            spacing: 12

                        // --- Jeu en cours / dernier jeu joué (carte vedette cliquable)
                        Rectangle {
                            id: featuredCard
                            Layout.fillWidth: true
                            Layout.preferredHeight: 112
                            radius: Theme.radiusSmall
                            readonly property var info: delegate.featuredInfo
                            readonly property var game: info ? info.game : null
                            readonly property bool running: info ? info.running : false
                            readonly property bool launching: delegate.isGameLaunching(game)
                            readonly property bool hasError: delegate.isGameLaunchError(game)
                            color: featuredMouse.containsMouse && !consolePane.launchBusy
                                   ? Theme.surfaceActive
                                   : (running ? Theme.accentSoft : Theme.surfaceHover)
                            border.width: 1
                            border.color: hasError ? Theme.danger
                                          : (featuredMouse.containsMouse && !consolePane.launchBusy ? Theme.accent
                                             : (running ? Theme.accent : Theme.borderStrong))
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            RowLayout {
                                anchors { fill: parent; leftMargin: 8; rightMargin: 14; topMargin: 8; bottomMargin: 8 }
                                spacing: 14

                                GameCover {
                                    coverSize: 96
                                    radiusPx: 12
                                    url: featuredCard.game ? featuredCard.game.coverUrl : ""
                                    fallbackUrls: featuredCard.game && featuredCard.game.coverFallbackUrls ? featuredCard.game.coverFallbackUrls : []
                                    conceptId: featuredCard.game ? (featuredCard.game.conceptId || "") : ""
                                    name: featuredCard.game ? featuredCard.game.name : ""
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 4

                                    // Badge : EN COURS (point vert) ou DERNIER JEU
                                    RowLayout {
                                        spacing: 6
                                        Rectangle {
                                            Layout.preferredWidth: 7
                                            Layout.preferredHeight: 7
                                            Layout.alignment: Qt.AlignVCenter
                                            radius: 3.5
                                            color: featuredCard.running ? Theme.success : Theme.textFaint
                                        }
                                        Label {
                                            Layout.alignment: Qt.AlignVCenter
                                            text: featuredCard.running ? qsTr("EN COURS") : qsTr("DERNIER JEU")
                                            color: featuredCard.running ? Theme.success : Theme.textFaint
                                            font.pixelSize: Theme.tiny
                                            font.weight: Font.DemiBold
                                            font.letterSpacing: 0.6
                                        }
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: featuredCard.game ? featuredCard.game.name : ""
                                        color: Theme.text
                                        font.pixelSize: Theme.h2
                                        font.weight: Font.DemiBold
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }

                                    Label {
                                        Layout.fillWidth: true
                                        text: featuredCard.hasError
                                              ? consolePane.launchErrorText
                                              : (featuredCard.launching
                                                 ? consolePane.launchStageText()
                                                 : consolePane.gameInfoText(featuredCard.game, featuredCard.running))
                                        color: featuredCard.hasError ? Theme.danger : Theme.textMuted
                                        font.pixelSize: Theme.small
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                }

                                // Bouton visuel « Lancer » / indicateur de lancement
                                Rectangle {
                                    Layout.alignment: Qt.AlignVCenter
                                    visible: !featuredCard.launching
                                    implicitWidth: launchPill.implicitWidth + 28
                                    implicitHeight: 36
                                    radius: Theme.radiusSmall
                                    color: featuredMouse.containsMouse && !consolePane.launchBusy ? Theme.accentHover : Theme.accent
                                    opacity: consolePane.launchBusy ? 0.55 : 1.0
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on opacity { NumberAnimation { duration: 120 } }
                                    RowLayout {
                                        id: launchPill
                                        anchors.centerIn: parent
                                        spacing: 7
                                        Label {
                                            Layout.alignment: Qt.AlignVCenter
                                            text: "▶"
                                            color: "#FFFFFF"
                                            font.pixelSize: 10
                                        }
                                        Label {
                                            Layout.alignment: Qt.AlignVCenter
                                            text: qsTr("Lancer")
                                            color: "#FFFFFF"
                                            font.pixelSize: Theme.body
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }
                                RowLayout {
                                    Layout.alignment: Qt.AlignVCenter
                                    visible: featuredCard.launching
                                    spacing: 8
                                    BusyIndicator {
                                        running: parent.visible
                                        implicitWidth: 22
                                        implicitHeight: 22
                                    }
                                    Label {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: consolePane.launchStageText()
                                        color: Theme.text
                                        font.pixelSize: Theme.body
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }

                            MouseArea {
                                id: featuredMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !!featuredCard.game && !consolePane.launchBusy
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: delegate.startGame(featuredCard.game)
                            }
                        }

                        // --- Erreur de lancement pour un jeu de la grille
                        Rectangle {
                            visible: delegate.hasOtherError
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            radius: Theme.radiusSmall
                            color: "#2A1416"
                            border.width: 1
                            border.color: Theme.danger
                            Label {
                                anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                                verticalAlignment: Text.AlignVCenter
                                text: consolePane.launchErrorText
                                color: Theme.danger
                                font.pixelSize: Theme.small
                                elide: Text.ElideRight
                            }
                        }

                        // --- Grille des autres jeux (retour à la ligne automatique)
                        Flow {
                            id: gamesFlow
                            Layout.fillWidth: true
                            Layout.preferredHeight: implicitHeight
                            visible: delegate.otherGames.length > 0
                            spacing: 10
                            readonly property int cardWidth: 132
                            readonly property int cardHeight: 170

                            Repeater {
                                model: delegate.otherGames
                                delegate: Rectangle {
                                    id: gameCard
                                    width: gamesFlow.cardWidth
                                    height: gamesFlow.cardHeight
                                    radius: 12
                                    readonly property bool launching: delegate.isGameLaunching(modelData)
                                    readonly property bool hasError: delegate.isGameLaunchError(modelData)
                                    readonly property bool dimmed: consolePane.launchBusy && !launching
                                    color: cardMouse.containsMouse && !consolePane.launchBusy ? Theme.surfaceHover : "transparent"
                                    border.width: 1
                                    border.color: hasError ? Theme.danger
                                                  : (launching ? Theme.accent
                                                     : (cardMouse.containsMouse && !consolePane.launchBusy ? Theme.borderStrong : "transparent"))
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                    Behavior on border.color { ColorAnimation { duration: 120 } }

                                    ColumnLayout {
                                        anchors { fill: parent; margins: 4 }
                                        spacing: 5

                                        Item {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: 124
                                            Layout.preferredHeight: 124
                                            GameCover {
                                                anchors.fill: parent
                                                coverSize: 124
                                                radiusPx: 10
                                                url: modelData.coverUrl
                                                fallbackUrls: modelData.coverFallbackUrls ? modelData.coverFallbackUrls : []
                                                conceptId: modelData.conceptId || ""
                                                name: modelData.name
                                            }
                                            Rectangle {
                                                anchors.fill: parent
                                                radius: 10
                                                color: "#B0080B10"
                                                visible: gameCard.launching
                                            }
                                            BusyIndicator {
                                                anchors.centerIn: parent
                                                visible: gameCard.launching
                                                running: gameCard.launching
                                                implicitWidth: 30
                                                implicitHeight: 30
                                            }
                                        }

                                        Label {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30
                                            text: modelData.name
                                            color: gameCard.dimmed ? Theme.textFaint : Theme.text
                                            font.pixelSize: Theme.tiny
                                            font.weight: Font.Medium
                                            horizontalAlignment: Text.AlignHCenter
                                            verticalAlignment: Text.AlignTop
                                            wrapMode: Text.Wrap
                                            maximumLineCount: 2
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: cardMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        enabled: !consolePane.launchBusy
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: delegate.startGame(modelData)
                                    }
                                }
                            }
                        }
                        }
                    }
                }
            }
        }
    }

    Connections {
        target: consolePane
        function onCloudRevisionChanged() { hostsView.forceLayout(); }
        function onCollapsedHostsChanged() { hostsView.forceLayout(); }
    }

    // ---------------------------------------------------------------- vignette de jeu
    component GameCover: Item {
        id: coverRoot
        property string url: ""
        property var fallbackUrls: []
        property string conceptId: ""
        property string name: ""
        property int radiusPx: 12
        property int coverSize: 96

        // Essaye successivement l'URL principale, les autres régions du Store, puis
        // l'artwork officiel du concept PlayStation Store (quand le Store n'expose pas
        // d'image titlecontainer pour ce titre, ex. ancien ID PPSA d'un jeu).
        property int attemptIndex: 0
        property string conceptArtUrl: ""
        property bool conceptRequested: false
        readonly property int fallbackCount: fallbackUrls ? fallbackUrls.length : 0
        readonly property bool usingConceptArt: attemptIndex > fallbackCount
        readonly property string currentSource: {
            if (usingConceptArt)
                return conceptArtUrl;
            if (attemptIndex > 0)
                return (fallbackUrls && fallbackUrls[attemptIndex - 1]) ? fallbackUrls[attemptIndex - 1] : "";
            return url;
        }
        implicitWidth: coverSize
        implicitHeight: coverSize
        onUrlChanged: resetCover()
        onFallbackUrlsChanged: resetCover()
        onConceptIdChanged: resetCover()

        function resetCover() {
            attemptIndex = 0;
            conceptArtUrl = "";
            conceptRequested = false;
        }

        function requestConceptArt() {
            if (!conceptId)
                return;
            var xhr = new XMLHttpRequest();
            var variables = encodeURIComponent(JSON.stringify({ conceptId: String(conceptId) }));
            var extensions = encodeURIComponent(JSON.stringify({
                persistedQuery: {
                    version: 1,
                    sha256Hash: "cc90404ac049d935afbd9968aef523da2b6723abfb9d586e5f77ebf7c5289006"
                }
            }));
            xhr.open("GET", "https://web.np.playstation.com/api/graphql/v1/op?operationName=metGetConceptById&variables="
                     + variables + "&extensions=" + extensions);
            xhr.setRequestHeader("Accept", "application/json");
            xhr.setRequestHeader("Content-Type", "application/json");
            xhr.setRequestHeader("x-psn-store-locale", consolePane.psnFrench ? "fr-fr" : "en-us");
            xhr.onreadystatechange = function() {
                if (xhr.readyState !== 4 || xhr.status !== 200)
                    return;
                try {
                    var doc = JSON.parse(xhr.responseText);
                    var concept = doc && doc.data ? doc.data.conceptRetrieve : null;
                    if (!concept)
                        return;
                    var media = ((concept.defaultProduct && concept.defaultProduct.media) || []).concat(concept.media || []);
                    var roles = ["PORTRAIT_BANNER", "GAMEHUB_COVER_ART", "EDITION_KEY_ART", "MASTER"];
                    var art = "";
                    for (var r = 0; r < roles.length && art.length === 0; r++) {
                        for (var i = 0; i < media.length; i++) {
                            var m = media[i];
                            if (m && m.type === "IMAGE" && m.role === roles[r] && m.url) {
                                art = m.url;
                                break;
                            }
                        }
                    }
                    if (art.length > 0) {
                        coverRoot.conceptArtUrl = art + (art.indexOf("?") >= 0 ? "&" : "?") + "w=300&h=300";
                        coverRoot.attemptIndex = coverRoot.fallbackCount + 1;
                    }
                } catch (e) {
                    console.log("Replay: artwork concept error: " + e);
                }
            };
            xhr.send();
        }

        function tryNextSource() {
            if (attemptIndex < fallbackCount) {
                attemptIndex += 1;
                return;
            }
            if (attemptIndex === fallbackCount && !conceptRequested && conceptId.length > 0) {
                conceptRequested = true;
                requestConceptArt();
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: coverRoot.radiusPx
            color: Theme.accentSoft
            border.width: 1
            border.color: Theme.border
            visible: coverImage.status !== Image.Ready
            Label {
                anchors.centerIn: parent
                text: consolePane.gameInitials(coverRoot.name)
                color: Theme.textMuted
                font.pixelSize: Math.round(coverRoot.coverSize * 0.28)
                font.weight: Font.DemiBold
            }
        }

        Image {
            id: coverImage
            anchors.fill: parent
            source: coverRoot.currentSource
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            verticalAlignment: coverRoot.usingConceptArt ? Image.AlignTop : Image.AlignVCenter
            smooth: true
            visible: status === Image.Ready
            onStatusChanged: {
                if (status === Image.Error)
                    coverRoot.tryNextSource();
            }
            layer.enabled: visible
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: coverMask
            }
        }

        Rectangle {
            id: coverMask
            anchors.fill: parent
            radius: coverRoot.radiusPx
            color: "white"
            visible: false
            layer.enabled: true
        }
    }

    // ---------------------------------------------------------------- accueil premier lancement
    // Proposé uniquement si aucune console n'est enregistrée et aucun compte PSN n'est connecté.
    ColumnLayout {
        id: onboardingPane
        anchors.centerIn: parent
        spacing: 16
        visible: hostsView.count === 0 && !Chiaki.settings.psnAuthToken
        width: Math.min(680, Math.max(320, consolePane.width - 2 * consolePane.sideMargin))

        Label {
            Layout.alignment: Qt.AlignHCenter
            text: qsTr("Bienvenue sur Replay")
            color: Theme.text
            font.pixelSize: Theme.h1
            font.weight: Font.DemiBold
        }
        Label {
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: 540
            text: qsTr("Pour commencer, connectez votre compte PSN ou ajoutez votre PlayStation.")
            color: Theme.textMuted
            font.pixelSize: Theme.body
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: 6
            spacing: 16

            // Option 1 : connexion du compte PSN (récupère la console et les jeux)
            Rectangle {
                Layout.preferredWidth: 300
                Layout.preferredHeight: 176
                radius: Theme.radius
                color: psnCardMouse.containsMouse ? Theme.surfaceActive : Theme.surface
                border.width: 1
                border.color: psnCardMouse.containsMouse ? Theme.accent : Theme.borderStrong
                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on border.color { ColorAnimation { duration: 120 } }

                ColumnLayout {
                    anchors { fill: parent; margins: 18 }
                    spacing: 8
                    RowLayout {
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            radius: 19
                            color: Theme.accentSoft
                            Label {
                                anchors.centerIn: parent
                                text: "PSN"
                                color: Theme.accent
                                font.pixelSize: Theme.tiny
                                font.weight: Font.Bold
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Connecter mon compte PSN")
                            color: Theme.text
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        text: qsTr("Récupérez automatiquement votre console et vos jeux, sans code PIN.")
                        color: Theme.textMuted
                        font.pixelSize: Theme.small
                        wrapMode: Text.Wrap
                        verticalAlignment: Text.AlignTop
                    }
                    Label {
                        text: qsTr("Continuer →")
                        color: Theme.accent
                        font.pixelSize: Theme.small
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: psnCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showPSNTokenDialog(false)
                }
            }

            // Option 2 : ajout manuel de la console
            Rectangle {
                Layout.preferredWidth: 300
                Layout.preferredHeight: 176
                radius: Theme.radius
                color: localCardMouse.containsMouse ? Theme.surfaceActive : Theme.surface
                border.width: 1
                border.color: localCardMouse.containsMouse ? Theme.accent : Theme.borderStrong
                Behavior on color { ColorAnimation { duration: 120 } }
                Behavior on border.color { ColorAnimation { duration: 120 } }

                ColumnLayout {
                    anchors { fill: parent; margins: 18 }
                    spacing: 8
                    RowLayout {
                        spacing: 10
                        Item {
                            Layout.preferredWidth: 38
                            Layout.preferredHeight: 38
                            Image {
                                anchors.centerIn: parent
                                source: "image://svg/console-ps5#light_on"
                                sourceSize: Qt.size(34, 34)
                                width: 34
                                height: 34
                                fillMode: Image.PreserveAspectFit
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Ajouter ma PlayStation")
                            color: Theme.text
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            wrapMode: Text.Wrap
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        text: qsTr("Enregistrez votre console manuellement avec son adresse et son code d'appairage.")
                        color: Theme.textMuted
                        font.pixelSize: Theme.small
                        wrapMode: Text.Wrap
                        verticalAlignment: Text.AlignTop
                    }
                    Label {
                        text: qsTr("Continuer →")
                        color: Theme.accent
                        font.pixelSize: Theme.small
                        font.weight: Font.DemiBold
                    }
                }

                MouseArea {
                    id: localCardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showManualHostDialog()
                }
            }
        }
    }

    // ---------------------------------------------------------------- vide (PSN connecté mais aucune console)
    ColumnLayout {
        anchors.centerIn: parent
        spacing: 8
        visible: hostsView.count === 0 && !!Chiaki.settings.psnAuthToken
        Label {
            text: qsTr("No consoles yet")
            color: Theme.textMuted
            font.pixelSize: Theme.h2
            Layout.alignment: Qt.AlignHCenter
        }
        Label {
            text: qsTr("Allumez votre PlayStation ou ajoutez-la avec « Ajouter une console ».")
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
                hoverEnabled: true
                implicitWidth: 40
                implicitHeight: 40
                icon.source: "qrc:/icons/discover-" + (checked ? "" : "off-") + "24px.svg"
                icon.width: 20
                icon.height: 20
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: parent.hovered ? Theme.surfaceHover : "transparent"
                    border.width: 1
                    border.color: parent.hovered ? Theme.borderStrong : Theme.border
                }
                ToolTip.text: qsTr("Auto-discover consoles on local network")
                ToolTip.visible: hovered
            }

            Item { Layout.fillWidth: true }

            RoundButton {
                id: settingsButton
                flat: true
                focusPolicy: Qt.NoFocus
                hoverEnabled: true
                implicitWidth: 40
                implicitHeight: 40
                icon.source: "qrc:/icons/settings-20px.svg"
                icon.width: 22
                icon.height: 22
                onClicked: root.showSettingsDialog()
                background: Rectangle {
                    radius: Theme.radiusSmall
                    color: parent.hovered ? Theme.surfaceHover : "transparent"
                    border.width: 1
                    border.color: parent.hovered ? Theme.borderStrong : Theme.border
                }
                ToolTip.text: qsTr("Settings")
                ToolTip.visible: hovered
            }
        }
    }
}