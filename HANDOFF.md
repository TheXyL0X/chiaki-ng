# HANDOFF.md — passation du projet « Replay »

> **Pour l'IA qui reprend le travail.** Lis ce fichier en entier avant toute modification.
> Dernière mise à jour : 23/12/2026.

## 0. Où on en est (état réel du dépôt)

- Dépôt **public** : `https://github.com/TheXyL0X/chiaki-ng`, branche `main`.
  Tout le travail est poussé ; `git pull` suffit.
- Dernier commit : voir `git log -1`. La release `replay-1.10.3-abf0a8b6` (**Latest**,
  stable, 23/12/2026) contient tout jusqu'à `abf0a8b6` : correctifs de latence `f51dc371`
  (pacing direct-frame, décodeur matériel auto, polling manette 2 ms précis, timer Windows
  1 ms) et bump de version 1.10.3 — voir §23.
- Releases :
  - `replay-1.10.3-abf0a8b6` (**Latest**) — `build-replay-release.yml` run `51391968512` :
    installateur Windows signé + zip portable + AppImage Linux, notes FR.
  - `replay-1.10.2-a7349fd2` (23/12/2026) : build précédent, remplacé.
  - **Les releases plus anciennes ont été supprimées** (avec leurs tags, à la demande de
    l'utilisateur). Ne pas s'y référer pour l'auto-updater : seule la Latest compte.
  - Les releases créées par `build-replay-release.yml` (tag `replay-*`) sont **stables**
    (`prerelease: false`, `make_latest: true`) et portent des notes en français.
- **Machine de dev principale : Windows** (`C:\Users\Justine\Documents\chiaki-ng-fork\chiaki-ng`).
  Elle **ne peut pas compiler** (Smart App Control) → tous les builds passent par **GitHub Actions**.
- **Machine de relève : Linux, allumée 24 h/24.** C'est là que doit se faire le port Linux (§2).

## 1. C'est quoi ce projet

**Replay** = client Remote Play PS4/PS5 **100 % gratuit**, fork de
[chiaki-ng](https://github.com/chiaki-ng/chiaki-ng) (licence **AGPL-3.0**).
Moteur de streaming inchangé (latence minimale), interface refaite (thème sombre « Replay »),
traduction FR/EN, appairage PSN **sans PIN**, et maintenant **mise à jour intégrée**.

- ⚠️ **Ne jamais copier du code, des assets ou des textes de PXPlay ou de Sony.**
- AGPL-3.0 : conserver les en-têtes de licence ; le dépôt public fait office de source distribuée.

## 2. Priorité : le port Linux

Le PC Windows ne compile pas → la machine Linux est le seul endroit où on peut builder en local.
Ce qui est **déjà** en place (ajouté au commit `4b1ba93e`) :

- `scripts/build-linux.sh` — configure + build + tests (`./scripts/build-linux.sh`,
  `BUILD_DIR=... JOBS=...`).
- `docs/linux-build.md` — liste complète des dépendances Debian/Fedora/Arch, options CMake,
  lancement **sans écran** (`QT_QPA_PLATFORM=offscreen`).
- `.github/workflows/build-replay-release.yml` — sur un tag `replay-*` : build **AppImage**
  (ubuntu-latest) + portable zip Windows + **installateur Windows signé**, attachés à la release.
- `Updater` (`gui/src/updatemanager.cpp`) : sur Linux il ne s'auto-remplace que si l'app tourne
  **depuis une AppImage** ; sinon il ouvre la page des releases (Flatpak → `flatpak update`).

À faire sur la machine Linux :

1. `sudo apt install …` (voir `docs/linux-build.md`), puis `./scripts/build-linux.sh`.
2. Lancer `./build/gui/chiaki`, vérifier le thème, les icônes SVG, le login PSN
   (Qt6 WebEngine est requis pour le login PSN — le vérifier sur la distro utilisée).
3. Packager (AppImage via le workflow, ou `scripts/build-appimage.sh` upstream).
4. Publier une release avec les assets Linux.

## 3. Produire un build Windows (depuis n'importe quelle machine)

```bash
gh workflow run build-msys2.yml --repo TheXyL0X/chiaki-ng --ref main
gh run list --repo TheXyL0X/chiaki-ng --limit 1
gh run download <run-id> --repo TheXyL0X/chiaki-ng
```

- Build MSYS2/MinGW64, ~10 min. **Tous les `.exe`/`.dll` sont signés en CI**
  (`scripts/sign-windows-build.ps1`, certificat auto-signé `scripts/replay-signing.cer`,
  secrets `REPLAY_SIGNING_PFX_B64` / `REPLAY_SIGNING_PWD`, horodatage DigiCert).
- Pour tester sur le PC Windows, Smart App Control **doit être désactivé**
  (`HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy\VerifiedAndReputablePolicyState = 0`,
  puis **redémarrage**). La signature auto-signée seule ne suffit pas en mode « Activé ».
- Dossier de test local : `C:\Users\Justine\Documents\chiaki-ng-fork\replay\chiaki-ng-Win\`.

## 4. Ce qui est fait (ne pas refaire)

| Fonctionnalité | Où |
|---|---|
| Thème sombre « Replay » | `gui/src/qml/Theme.qml` (singleton `qmldir`), `MainView.qml`, `StreamMenuWindow.qml`, `Main.qml`, `qtquickcontrols2.conf` |
| i18n EN (source) + FR, **839 chaînes actives, 0 non traduite** | `gui/src/translations/` (`replay_fr.ts/.qm`, `qtbase_fr.qm`, `translations.qrc` → `:/i18n`), `QmlMainWindow::applyLanguage()` appelé **dans le constructeur**, sélecteur de langue (Réglages → Configuration), bascule à chaud via `QQmlEngine::retranslate()` |
| Écran d'accueil premier lancement (aucune console + aucun compte PSN) : deux cartes « Connecter mon compte PSN » / « Ajouter ma PlayStation » | `gui/src/qml/MainView.qml` (`onboardingPane`) — voir §17 |
| Détection automatique PS5 / version PS4 dans « Ajouter une console » (adresse IP → type + firmware, combo pré-sélectionné) | `gui/src/qmlbackend.cpp` (`probeHost`/`cancelHostProbe`, SRCH unicast) + `gui/src/qml/ManualHostDialog.qml` — voir §18 |
| Lanceur de jeux dans la carte console (jeu en cours / dernier jeu + grille de tous les jeux, clic → lancement + session) | `gui/src/qml/MainView.qml` 100 % QML (API cloud PSN `cloudAssistedNavigation`, pochettes via l'API publique du PS Store) — voir §16 |
| Appairage PS5 **sans PIN** via PSN | `gui/src/qmlbackend.cpp` : `psn_auto_hosts`, `visiblePsnAutoHosts()`, `displayServerAt()`, `autoRegister()` (holepunch PSN, `pin = 0`) ; carte « DISTANT » → Enregistrer |
| Boutons d'action **sous** les formulaires | `gui/src/qml/DialogView.qml` (`buttonInToolbar: false` + `footerBar`), `ManualHostDialog.qml`, `RegistDialog.qml`, `PSNLoginDialog.qml` |
| Diagramme DualSense interactif | `gui/src/qml/SettingsDialog.qml` (onglet Manettes) + `gui/res/controller-dualsense.svg`, `check-24px.svg` |
| Identité « Replay » : icône de fenêtre + logo À propos | `gui/res/replay-icon.svg` (`resources.qrc`), `gui/src/main.cpp` (`setWindowIcon`), `SettingsDialog.qml` (À propos) |
| Icônes de consoles maison (PS4/PS5) | `gui/res/console-ps4.svg`, `console-ps5.svg` — le provider `gui/src/qmlsvgprovider.cpp` peint `light_on`/`light_standby` puis `console` : le halo vient d'un groupe plus large peint dessous |
| Colonne de contenu centrée (max 1180 px) | `gui/src/qml/MainView.qml` (`contentMaxWidth`, `sideMargin`) |
| Mode dev « QML depuis le disque » | `REPLAY_QML_DIR=<dossier qml>` + `run-replay-dev.cmd` — `QmlMainWindow::show()` charge `Main.qml` depuis le filesystem au lieu du `qrc` (les images `qrc:` restent celles du binaire) |
| Latence : décodage FFmpeg low-delay mono-thread | `lib/src/ffmpegdecoder.c` (+ presets dans `gui/src/settings.cpp`, `qmlsettings.cpp`) |
| Stabilité : buffer UDP 4 Mo | `lib/src/takion.c` |
| Mise à jour intégrée | `gui/src/updatemanager.cpp` (+ onglet Réglages → À propos) |
| Build Linux (script + doc + workflow release) | `scripts/build-linux.sh`, `docs/linux-build.md`, `.github/workflows/build-replay-release.yml` |

Pour ajouter une langue : dupliquer `replay_fr.ts` en `replay_<code>.ts`, traduire, `lrelease`,
ajouter au `translations.qrc`, déclarer le code dans `QmlMainWindow::availableLanguageCodes()`.
Régénérer : `scripts/replay-update-translations.sh`.

## 5. TODO / reste à faire

1. **Valider le streaming de bout en bout** : carte `PS5-155` → bouton **Jouer**
   (Remote Play via PSN, appairage déjà fait sans PIN). C'est le test qui reste.
2. **Valider sur la machine Linux** : build + lancement GUI + login PSN (WebEngine) + packaging.
3. **Publier une release stable** : pousser un tag `replay-*` (le workflow
   `build-replay-release.yml` est désormais « stable + notes FR ») pour remplacer la
   pre-release non signée `efe96823` et alimenter l'auto-updater (`/releases/latest`).
4. Lanceur de jeux (§16) : **valider le lancement réel** quand la PS5 est allumée /
   joignable (le clic a été testé avec la console hors ligne → commande créée puis
   délai dépassé + message d'erreur). La durée de jeu réelle (`playDuration`, API
   `gamelist/v2`) est refusée avec le jeton chiaki (scope insuffisant) : on affiche à la
   place la **dernière partie** (`lastAccessDateTime` de l'inventaire cloud).
5. PS4 : l'auto-enregistrement PSN ne concerne que la « Main PS4 Console ».
6. Plus de langues.
7. Optionnel : augmenter `retention-days` des artifacts CI (7 jours actuellement).
8. Optionnel : icône `.ico`/`.icns` « Replay » pour l'exécutable et le raccourci Windows
   (aujourd'hui `gui/chiaking.ico` reste celui de chiaki-ng ; l'icône de fenêtre est déjà
   la nouvelle, `replay-icon.svg`).

## 6. Fichiers clés

- `gui/src/qml/` : `MainView.qml` (cartes consoles), `StreamMenuWindow.qml`, `SettingsDialog.qml`
  (gros fichier : langue, manettes/DualSense, À propos + mises à jour, ~200 chaînes),
  `DialogView.qml` (bouton en pied de page), `Theme.qml`, `Main.qml`, `qml.qrc`, `qmldir`
- `gui/src/qmlbackend.cpp` / `gui/include/qmlbackend.h` : `hosts()`, `displayServerAt()`,
  `updatePsnHostsThread()`, `autoRegister()`, `psn_auto_hosts`, `psn_nickname_hosts`
- `gui/src/qmlmainwindow.cpp` / `.h` : `applyLanguage()`, `setLanguage()`,
  `availableLanguageCodes()`, `languageDisplayName()`, `QTranslator` (`:/i18n/replay_<code>`)
- `gui/src/updatemanager.cpp` / `gui/include/updatemanager.h` : vérification des releases
  `TheXyL0X/chiaki-ng`, download + remplacement atomique de l'AppImage
- `gui/include/settings.h` (`GetLanguage()`/`SetLanguage()`, clé `settings/language`, `auto`),
  `gui/src/settings.cpp`, `gui/src/qmlsettings.cpp`
- `lib/` : `ffmpegdecoder.c`, `takion.c`, `videoreceiver.c`, `audioreceiver.c`, `session.c`
- `scripts/` : `sign-windows-build.ps1`, `replay-signing.cer`, `Allow-Replay-WDAC.ps1`,
  `build-linux.sh`, `replay-update-translations.sh`
- `.github/workflows/` : `build-msys2.yml` (build Windows), `build-replay-release.yml` (release multi-OS)

## 7. Pièges connus

- **PC Windows** : Smart App Control bloque tout binaire non réputé, **y compris les DLL**
  (erreur `0xC0E90002` sur `libwinpthread-1.dll`, `avcodec-63.dll`…). Le certificat auto-signé
  ne suffit pas en mode « Activé » : il faut `VerifiedAndReputablePolicyState = 0` **+ redémarrage**.
  Le réglage registre n'est lu **qu'au boot**.
- **QML compilé dans le binaire** (`qml.qrc`) → tout changement QML = rebuild complet (~10 min CI).
  Pour itérer vite : lancer l'app avec `REPLAY_QML_DIR=<chemin>/gui/src/qml`
  (`run-replay-dev.cmd` le fait) ; l'UI est relue à chaque démarrage. **Les assets `qrc:`
  (icônes, SVG, traductions `.qm`) restent celles du binaire** : elles demandent un rebuild.
- Un dossier dont le nom finit par `.zip` piège `Get-ChildItem -Filter *.zip` : toujours `-File`.
- `gh release create` avec des chemins : utiliser `-File` (PowerShell) / chemins absolus.
- Push depuis le PC Windows : Git Credential Manager bloque →
  `git -c "http.extraheader=AUTHORIZATION: basic <base64(x-access-token:TOKEN)>" push origin main`
  (`gh auth token` donne le token). Sur Linux : `gh auth login` suffit.
- `lupdate`/`lrelease` sous Windows viennent de PySide6
  (`C:\Users\Justine\AppData\Local\Programs\Python\Python312\Lib\site-packages\PySide6\`),
  pas de MSYS2. `python.exe` marche ; `python -m pip` et les heredocs sont peu fiables.
- PowerShell : `Get-Content`/`Get-ItemProperty` affichent des accents mojibake en console
  (artefact d'affichage uniquement, les fichiers sont corrects).

## 8. Comptes & accès

- GitHub : utilisateur **TheXyL0X**, dépôt public `TheXyL0X/chiaki-ng`.
- Secrets Actions : `REPLAY_SIGNING_PFX_B64`, `REPLAY_SIGNING_PWD` (ne jamais les commiter).
- Le compte PSN de l'utilisateur est connecté dans l'app ; la PS5 doit avoir Remote Play activé.

## 9. Derni�re it�ration (2026-12-16)

- PsnView.qml : le BusyIndicator est remplac� par une barre de progression + pourcentage
  en direct. Comme le moteur ne remonte pas d'avancement en octets, le pourcentage est d�riv�
  des �tapes PsnConnectState (12 % attente Internet, 28 % initiation, 42/55 % enregistrement/liaison,
  72 % enregistr�, 86 % connexion de donn�es, 100 % termin�) et liss� par un timer 100 ms
  (displayProgress -> 	argetProgress).
- Catalogue FR r�par� : des entr�es avaient �t� d�cal�es (boutons d'en-t�te affichant
  « enregistrement sans PIN disponible »/« non appair� »). D�sormais : Actualiser PSN,
  Ajouter une console, R�glages, etc. 778 traductions, 0 non termin�e.
- MainView.qml : warning Unable to assign [undefined] to bool corrig� (!!modelData.app).
- Build CI 49847398052 (commit 2765fa0) install� et sign�.
- Note de test : une fois la fen�tre pass�e en plein �cran sans bordure (pendant la connexion PSN),
  les captures d'�cran GDI/PrintWindow montrent une image fig�e de l'�cran principal (surface MPO) ;
  ce n'est pas un bug d'affichage. V�rifier via les logs ou � l'�il.

## 10. Profil PSN réel + corrections de mise en page (2026-12-16, commit 0e794eb2)

- **Profil PSN réel dans l'en-tête** (100 % QML, aucun changement C++) :
  - MainView.qml interroge l'API PSN avec le jeton OAuth du compte :
    `GET https://us-prof.np.community.playstation.net/userProfile/v1/users/me/profile2?fields=npId,onlineId,accountId,avatarUrls`
    avec `Authorization: Bearer <psnAuthToken>` (XMLHttpRequest QML).
  - Récupère `profile.onlineId` (pseudo) et `profile.avatarUrls` (taille `l`, http -> https).
  - Avatar affiché en cercle via `QtQuick.Effects.MultiEffect` (masque `Rectangle` radius 18) ;
    repli sur cercle `Theme.accentSoft` + initiale du pseudo tant que l'image n'est pas prête.
  - Relance auto quand `psnAuthToken`/`psnAccountId` changent (connexion, déconnexion, refresh),
    retry x3 toutes les 2,5 s sur erreur HTTP, `Chiaki.refreshPsnToken()` sur 401/403.
  - Le chiffre « 6 » (initiale de `psnAccountId`) n'est plus affiché.
- **Mise en page** : profil PSN et badge de statut passés de `Item` 0x0 à `RowLayout` (fini les
  chevauchements) ; sous-titre sans doublon « PlayStation 5 · PlayStation 5 » ; warning `modelData.app`
  corrigé (`!!modelData.app`).
- Catalogue FR : « PSN connecté » ajoutée (778 traductions, 0 non terminée).
- **Pas de rebuild CI lancé** (à la demande de l'utilisateur) : l'interface actuelle est testée en mode
  dev via `REPLAY_QML_DIR` ; un build CI `build-msys2.yml` reste nécessaire pour l'installer dans le binaire.

## 11. Anti-doublon « Ajouter une console » (2026-12-17)

- ManualHostDialog.qml refondu :
  - la liste « Consoles enregistrées » n'affiche plus que les consoles appairées **pas déjà présentes**
    dans la liste principale (même MAC ou même pseudo qu'une carte découverte / PSN / manuelle) ;
  - si toutes les consoles appairées sont déjà listées, le sélecteur est masqué et un message
    l'indique (la console saisie sera enregistrée à la première connexion) ;
  - validation de l'adresse : IP v4/IPv6 ou nom d'hôte sans espaces, sinon message d'erreur ;
    adresse déjà utilisée par une console de la liste refusée ;
  - bouton « Ajouter » désactivé tant que ce n'est pas valide ; mise en page centrée (600 px max).
- 4 nouvelles chaînes traduites en FR (782 traductions, 0 non terminée).
- Entrée manuelle parasite « PlayStation 5 » (manual_hosts) supprimée du registre de test.
- Testé en mode dev (REPLAY_QML_DIR) : un seul carte PS5-155, dialogue sans doublon, erreur rouge
  sur « PlayStation 5 », bouton actif sur une IP valide. Aucun rebuild CI lancé.

## 12. Ajout de console unifié : ajout + enregistrement sur une seule page (2026-12-17)

- ManualHostDialog.qml refondu en véritable page « Ajouter une console » :
  - champs sur la même page : adresse de l'hôte, code PIN Remote Play (8 chiffres), code PIN
    console facultatif (4 chiffres), console (liste PS5 / PS4 selon firmware), PSN Account-ID
    (prérempli depuis le compte PSN connecté ; sinon boutons Connexion PSN / Recherche publique) ;
  - le bouton « Enregistrer » crée l'entrée manuelle **et lance immédiatement l'enregistrement**
    (plus besoin de cliquer sur la carte puis sur « Enregistrer » dans un second dialogue) ;
  - si des consoles appairées ne sont pas encore dans la liste, un sélecteur « Consoles enregistrées »
    propose « Nouvelle console » (par défaut) ou une console appairée à relier à l'adresse (bouton
    « Ajouter », sans champs d'enregistrement) ;
  - la fenêtre de journal d'enregistrement (Cancel/Close → Fermer) est intégrée au dialogue et
    affiche « Console enregistrée avec succès » ou « Échec de l'enregistrement » ;
  - validation d'adresse conservée (IP v4/v6 ou nom d'hôte, adresse déjà listée refusée).
- Main.qml : nouveau drapeau oot.suppressRegistDialog pour que connectToHost() prépare la
  cible d'enregistrement (egist_dialog_server) sans rouvrir RegistDialog par-dessus.
- Traductions FR : 19 chaînes du nouveau contexte + « Host: » → « Adresse de la console : » ;
  catalogue à 796 traductions, 0 non terminée.
- Testé en mode dev (REPLAY_QML_DIR) : formulaire centré, bouton inactif puis actif une fois
  adresse + PIN saisis, enregistrement vers 192.168.1.50 → journal intégré, échec affiché,
  aucun second dialogue ; entrée de test supprimée du registre, app relancée propre.
  (En mode dev les libellés du nouveau contexte restent en anglais : le .qm embarqué dans le binaire
  date d'avant ; ils seront en FR après le prochain build CI.) Aucun workflow CI lancé.

## 13. Dialogue « Ajouter une console » simplifié : local clair et PSN automatique (2026-12-17)

- ManualHostDialog.qml :
  - note en tête : « Connexion locale par IP. Pour jouer à distance via PSN, aucune adresse
    n'est nécessaire : la console apparaît automatiquement une fois PSN connecté. » ;
  - champ renommé « Adresse IP de la console : » ;
  - **PSN Account-ID masqué quand le compte PSN est connecté** (l'identifiant du compte est
    utilisé silencieusement pour l'enregistrement, requis par le protocole PS5) ; le champ
    + Connexion PSN / Recherche publique ne réapparaissent que si aucun compte PSN n'est lié ;
  - « Code PIN de la console » et « Console » (PS5/PS4) repliés sous « Options avancées »
    (par défaut : PS5, sans code PIN console) → formulaire réduit à IP + Code PIN Remote Play ;
  - le reste inchangé : enregistrement immédiat depuis la page, journal intégré, sélecteur
    « Nouvelle console » / console appairée si nécessaire, validation d'adresse.
- Traductions FR : 3 nouvelles chaînes + « Host: » → « Adresse de la console : » (RegistDialog) ;
  catalogue 798 traductions, 0 non terminée.
- Testé en mode dev : formulaire épuré (note, IP, PIN, Options avancées), bascule avancée
  affiche Code PIN console + Console=PS5, PSN Account-ID absent (compte connecté).
  Aucun workflow CI lancé.

## 14. Carte console : seul le bouton Jouer lance la session + animation au survol (2026-12-17)

- MainView.qml :
  - suppression du onClicked: connectToHost() sur le delegate de la carte : cliquer n'importe
    où sur la tuile ne lance plus le contrôle à distance ; seul le bouton « Jouer » (ou
    « Enregistrer » pour une console non appairée) appelle delegate.connectToHost() ;
  - bouton Jouer : hoverEnabled: true (indispensable, le survol était inactif par défaut),
    mise à l'échelle animée (1.05 au survol, 0.95 à l'appui, easing OutCubic 140 ms), couleur
    éclaircie (#4A93FF), bordure claire et halo bleu qui s'étend/s'estompe (160-180 ms), curseur main ;
  - hoverEnabled: true ajouté aux autres boutons de l'en-tête, des actions de tuile et du pied
    qui utilisaient déjà hovered (leur survol est maintenant visible).
- Testé en mode dev : survol de « Jouer » → halo + agrandissement + éclaircissement (pixel #4A93FF),
  clic au centre de la tuile → aucune nouvelle ligne de log / aucun lancement de session.
- Aucune nouvelle chaîne (traductions inchangées). Aucun workflow CI lancé.

## 15. Survol du bouton Jouer : simple contour blanc (2026-12-17)

- Retour utilisateur : le halo + agrandissement + éclaircissement du bouton « Jouer » faisait moche.
- MainView.qml : suppression du halo (playGlow), de la mise à l'échelle et de la couleur
  éclaircie ; au survol, seul un contour blanc de 1 px apparaît (fondu 120 ms), le fond reste
  Theme.accent (plus foncé à l'appui). Curseur main conservé.
- Vérifié en dev : bouton « Jouer » survolé → contour blanc fin, aucun halo.
- Aucune nouvelle chaîne. Aucun workflow CI lancé.

## 16. Lanceur de jeux dans la carte console (2026-12-17)

- **100 % QML** dans `MainView.qml` (aucune modif C++, hot-reload en mode dev) :
  - inventaire des jeux installés par console : `GET https://web.np.playstation.com/api/cloudAssistedNavigation/v2/users/me/clients?platform=PS5&includeFields=device,systemData&limit=10&offset=0`
    (Bearer `Chiaki.settings.psnAuthToken`, `Accept-Language: fr-FR`) ; on garde
    `displayLocationSpace == "game"`, tri par `lastAccessDateTime` décroissant ; les
    consoles cloud sont associées aux cartes par `duid` puis par nom (`device.name`) ;
  - pochette : API publique du PS Store
    `https://store.playstation.com/store/api/chihiro/00_09_000/titlecontainer/FR/fr/999/<npTitleId>/image?w=300&h=300`
    (23/24 pochettes OK ; repli initiales sur fond accent pour les jeux delistés/404) ;
  - jeu « en cours » = `running_app_titleid` de la découverte LAN quand la console est
    active ; sinon le jeu le plus récent de l'inventaire est affiché comme « dernier jeu » ;
    si le jeu lancé n'est pas dans l'inventaire cloud, il est ajouté en tête ;
  - clic sur la carte vedette ou une vignette de la grille (les autres jeux, retour à la
    ligne auto) → `launchGame()` : POST `.../users/me/commands` `launchTitle`
    (`titleIds: [<titleId sans _00>]`, `duid` cloud), puis interrogation toutes les 1,5 s de
    `GET .../commands?platform=PS5&commandIds=<id>&commandStatus=executing%2Ccompleted&includeFields=actions%2CcommandDetail`
    ; pendant l'attente : spinner sur la vignette + « Lancement… » / « Réveil de la
    console… » (action `wakeup` en `processing`) ; dès que `commandStatus == "completed"`
    avec résultat OK (ou `n/a`), la session se connecte comme le bouton Jouer
    (`Chiaki.connectToHost`, index retrouvé par mac/duid/nom). Délai max 90 s ;
  - erreurs (console injoignable, délai dépassé, session PSN expirée, réseau, HTTP) :
    texte rouge dans la carte vedette ou bandeau rouge sous celle-ci (si le jeu cliqué est
    dans la grille) + bordure rouge sur la vignette, effacé au bout de 12 s ;
  - `chips` : badge « EN COURS » (vert) ou « DERNIER JEU » (gris), info
    « Dernière partie : <aujourd'hui/hier/il y a N jours/dd/mm/aaaa> · <taille> ».
  - bouton « Réduire / Développer » à droite de la ligne « Autres jeux (N) » (pastille
    `surfaceHover` bordée, bordure accent au survol, chevron accent sans fond, padding
    14/16 × 9) : replie la carte vedette + la grille (état par console dans
    `collapsedHosts`, **déroulé par défaut**, désactivé pendant un lancement) ; la
    hauteur de la tuile s'ajuste seule.
- **Statut de la console (badge sous le nom)** : plus de « À DISTANCE » permanent.
  - en ligne = découverte LAN `state == "active"` OU `consoleAvailability.availabilityStatus`
    du profil PSN (`profile2`, champ ajouté à `psnProfileUrl`) différent de `offline` ;
  - en veille = découverte LAN `state == "standby"` ;
  - hors ligne = « HORS LIGNE · VU <dernière synchro cloud> » (max de `updatedDateTime`
    du client / `device` / `systemData` dans la réponse `clients`), format
    aujourd'hui/hier à HH:mm, « il y a N jours », sinon date jj/mm/aaaa ;
  - rafraîchi toutes les 120 s (`presenceRefreshTimer` : `loadCloudGames(true)` +
    `loadPsnProfile()`, mis en pause pendant une session ; voir §22).
- **Limitation documentée** : la durée de jeu (`playDuration` de `gamelist/v2`) exige le
  scope mobile, refusé (403) avec le jeton chiaki ; `basicPresences` également (403) →
  la « dernière partie » (date `lastAccessDateTime` de l'inventaire cloud, mis à jour par
  la console) remplace le temps de jeu. `lastAccessDateTime` peut dater si la console n'a
  pas resynchronisé son inventaire. De même `consoleAvailability` est au niveau du compte
  (une seule console disponible), pas par console.
- Traductions FR : les 27 chaînes du lanceur (statut, dates, tailles, états de lancement,
  erreurs, « Réduire/Développer », « Autres jeux ») et les 8 chaînes de l'accueil (§17)
  ont une **source directement en français** (comme les autres badges de `MainView.qml`) :
  elles s'affichent en français même en mode dev avec l'ancien `.qm` embarqué, sans
  rebuild. Catalogue mis à jour via `lupdate ..\qml -ts replay_fr.ts` puis `lrelease` →
  **752 traductions actives, 0 non terminée** (identité pour ces chaînes ; 133 anciennes
  entrées anglaises passées en `vanished`).
- Testé en mode dev (console PS5-155 hors ligne / introuvable) : inventaire 1 console
  / 24 jeux chargé, pochettes OK, survol + clic sur une vignette → POST `launchTitle`
  accepté (`commandId`), état « lancement » (spinner, autres vignettes grisées), puis
  échec au délai de 90 s avec bandeau d'erreur ; aucun lancement de session.
  **Pas encore testé avec la PS5 allumée/joignable.** Aucun workflow CI lancé.

## 17. Accueil premier lancement (onboarding) (2026-12-17)

- **100 % QML** dans `MainView.qml` (`onboardingPane`), affiché **uniquement** quand
  `hostsView.count === 0 && !Chiaki.settings.psnAuthToken` (aucune console enregistrée
  et aucun compte PSN connecté) : titre « Bienvenue sur Replay », sous-titre, et deux
  cartes cliquables côte à côte (300×176, fond `surface`, bordure accent au survol) :
  - **« Connecter mon compte PSN »** (puce « PSN ») → `root.showPSNTokenDialog(false)`
    (même dialogue que Réglages → « Se connecter à PSN » : URL PSN à ouvrir/coller,
    ou WebEngine intégré quand QtWebEngine est présent) ;
  - **« Ajouter ma PlayStation »** (icône console PS5) → `root.showManualHostDialog()`
    (dialogue « Ajouter une console » avec IP + code d'appairage).
  - chacune avec un texte d'explication et un lien « Continuer → » en accent.
- **Deux états vides distincts** :
  - sans PSN (`!psnAuthToken`) → `onboardingPane` (les deux cartes) ;
  - PSN connecté mais aucune console → message « Aucune console pour l'instant » +
    « Allumez votre PlayStation ou ajoutez-la avec « Ajouter une console ». ».
- **Garde dans `StackView.onActivated`** : la vue de connexion PSN automatique
  (`remotePlayAsk`) ne s'ouvre plus au démarrage s'il n'y a aucune console
  (`hostsView.count > 0` requis) — sinon, après avoir ouvert puis annulé le dialogue PSN,
  `remote_play_ask` restait à `true` et l'app rouvrait l'écran « Établissement de la
  connexion… » au lieu de l'accueil. L'accueil reste ainsi toujours le premier écran
  d'un compte vierge.
- Chaînes en source française (affichage FR immédiat en dev) + traductions identité dans
  `replay_fr.ts/.qm` (752 actives, 0 non terminée).
- Testé en mode dev avec registre temporairement vidé (sauvegarde/restauration
  `chiaki-reg-backup.reg` vérifiée : jetons PSN + `PS5-155` restaurés) : accueil affiché,
  clic carte PSN → dialogue « Configurer la connexion distante PSN automatique », retour
  flèche → accueil, clic carte PlayStation → « Add Console », retour → accueil ;
  au redémarrage avec `remote_play_ask=true` et aucune console → accueil (plus l'écran de
  connexion PSN). Aucun workflow CI lancé.

## 18. Détection automatique du type de console (2026-12-17)

- **But** : dans « Ajouter une console » (`ManualHostDialog.qml`), le choix
  « Console : » (PS5 / PS4 firmware ≥ 8.0 / ≥ 7.0 / < 7.0, dans les options avancées)
  n'est plus à faire à la main : dès qu'une adresse IP/nom d'hôte valide est saisie,
  l'app détecte la console et pré-sélectionne la bonne cible d'enregistrement.
- **C++ (`qmlbackend.cpp` / `qmlbackend.h`)** :
  - `Q_INVOKABLE void probeHost(const QString &host, const QJSValue &callback)` et
    `Q_INVOKABLE void cancelHostProbe()` ;
  - envoi des paquets **SRCH unicast** (même format que `chiaki_discovery_packet_fmt`)
    via deux `QUdpSocket` : port **987** avec `device-discovery-protocol-version:00020020`
    (PS4) et port **9302** avec `00030010` (PS5) ; résolution DNS async (`QHostInfo`) ;
    4 envois espacés de 600 ms puis timeout (~2,4 s) ; Windows : les erreurs ICMP
    « port unreachable » sur l'autre port sont ignorées ;
  - réponse parsée à la main (`parseHostProbeResponse`, exige `host-id`), type PS5 via
    `chiaki_discovery_host_is_ps5` (ou `host-type: PS5`), version via
    `chiaki_discovery_host_system_version_target` ; cible normalisée : PS5 → `1000100`,
    PS4 ≥ 8.0 → `1000`, 7.x → `900`, < 7.0 → `800` (PS4 inconnue → `1000` par défaut) ;
  - `QJSValue` ne convertit pas un `QVariantMap` : le callback reçoit **9 arguments
    simples** `(found, ps5, target, name, state, error, mac, systemVersion, address)` ;
    `state` = `ready` / `standby` / `unknown`, `error` = `invalid` / `resolve` / `timeout` ;
  - un compteur `probe_generation` invalide les détections précédentes (nouveau texte,
    nouvelle détection ou fermeture) ; `cancelHostProbe()` ferme sockets + timer.
- **QML (`ManualHostDialog.qml`)** :
  - `probeSupported = typeof Chiaki.probeHost === "function"` → **mode dégradé silencieux**
    avec l'ancien binaire en dev (`REPLAY_QML_DIR`) : pas de détection, comportement inchangé ;
  - `hostField.onTextChanged → scheduleProbe()` (anti-rebond **450 ms**), `startProbe()`
    passe l'adresse et applique `applyProbeResult(...)` ; `probeSeq` ignore les callbacks
    obsolètes ; fermeture du dialogue → `cancelHostProbe()` ;
  - ligne d'état **sous le champ IP** : « Recherche de la console… » (gris),
    « Console détectée : PS5 · PS5-155 » (vert `Theme.success`, + « (en veille) » si
    standby), « Aucune console détectée… » (orange `Theme.warning`) ;
  - `consoleTypeCombo.currentIndex = comboIndexForTarget(target)` ; si l'utilisateur choisit
    manuellement dans les options avancées (`onActivated → manualTargetOverride`), son choix
    est conservé jusqu'au prochain changement d'adresse ;
  - `canSubmit` est **bloqué pendant la détection** (`probeState === "probing"`) pour
    éviter un enregistrement avec la mauvaise cible.
- **Traductions** : 5 chaînes source FR (« Recherche de la console… », « Console détectée : %1 »,
  « en veille », etc.) + traduction FR des anciennes étiquettes PS4
  (« PS4 Firmware >= 8.0 » → « PS4 (micrologiciel ≥ 8.0) », etc.) → **757 actives,
  0 non terminée**.
- **Vérifications** : `qmlbackend.cpp` validé par `g++ -fsyntax-only` (MSYS2 MINGW64,
  Qt 6.12, stub `libplacebo/config.h` temporaire dans `%TEMP%\opencode\plstub`) ; rendu QML
  vérifié en dev par simulation temporaire (fichier réel restauré ensuite) : ligne verte
  « Console détectée : PS4 Firmware >= 8.0 · Ma PS4 (en veille) » et combo avancé
  pré-sélectionné, sans erreur QML. **La détection réelle n'a pas encore pu être testée**
  (PS5 hors ligne + ancien binaire en dev) : nécessite un **nouveau build/release** (C++)
  et une console allumée avec Remote Play actif. Aucun workflow CI lancé.

## 19. Piste Xbox (cadrage seul, 2026-12-18)

- **Rien n'est codé.** L'utilisateur a demandé si Replay pouvait aussi contrôler une Xbox ;
  réponse : oui, mais c'est un **second backend** (auth Microsoft, SmartGlass/Nano), pas
  une extension de chiaki-ng.
- **Document de référence : `XBOX-PLAN.md`** (racine du dépôt) — périmètre, références
  libres (OpenXbox, Greenlight MIT, XStreaming AGPL), architecture (`lib/xbox/` +
  `chiaki-xbox-lib`, façade `StreamSession` à deux implémentations, `lib/src/` intact),
  phases P0–P5 (~4–6 semaines MVP), **tester sans Xbox** (harnais mock en CI, Xbox One S
  d'occasion, bêta-testeurs), risques, décisions ouvertes.
- **Contrainte réelle** : l'utilisateur **n'a pas de Xbox** pour tester. P0 (socle +
  mock) et P1 (auth Microsoft) restent faisables sans console ; P2–P4 (appairage,
  Nano, vidéo/audio/entrée) exigent du matériel ou des bêta-testeurs.
- Aucune décision prise sur le lancement effectif du chantier ; aucune branche `xbox`
  créée ; aucun workflow CI lancé.

## 20. Refonte visuelle des Réglages (2026-12-18)

- **Objectif** : l'utilisateur trouvait l'écran Réglages peu attrayant ; refonte complète
  de la présentation **sans changer les réglages, ids, bindings, visibilités ni la
  navigation clavier/manette** (tous les `Chiaki.settings.*`, `KeyNavigation.*`,
  `Keys.onPressed`, `firstInFocusChain`/`lastInFocusChain` et fonctions de scroll/focus
  de l'ancien fichier ont été conservés).
- **Nouveaux contrôles réutilisables** (`gui/src/qml/controls/`, ajoutés à `qml.qrc`) :
  - `ReplayComboBox.qml` : liste déroulante sombre, flèche accent, popup arrondi large
    (`max(width, 420)`), même logique clavier que l'ancien `C.ComboBox` ;
  - `ReplaySwitch.qml` : interrupteur pastille 46×26 sans texte (remplace les cases à
    cocher), focus = bordure blanche ;
  - `ReplaySlider.qml` : piste fine + poignée ronde accent, focus = bordure blanche ;
  - `ReplayTextField.qml` : champ sombre, saisie au clic ou Entrée, propriété `error`
    (bordure rouge) pour les résolutions personnalisées ;
  - `ReplayButton.qml` : bouton arrondi 40 px, variantes `accent: true` (bleu) et
    `danger: true` (rouge sombre), anneau de focus blanc sur les boutons accent.
- **`SettingsDialog.qml` réécrit** :
  - `DialogView` modernisé globalement : barre translucide 76 px, bouton retour 44 px
    arrondi, titre centré 22 px `Theme.text`, en-tête droit discret `Theme.textMuted` ;
  - barre d'onglets en **pastilles** centrée (`TabBar` + `SettingsTab`, fond
    `Theme.surface`, onglet actif pilule `Theme.accent`) ; mêmes 9 onglets dans le même
    ordre (Général, Vidéo, Flux, Audio/Wi-Fi, Consoles, Clés, Manettes, Distant, Config),
    PageUp/PageDown inchangés ;
  - chaque onglet = `Flickable` centré largeur max 1040 px contenant des cartes
    (`SettingsCard` : fond `Theme.surface`, bordure `Theme.border`, rayon 16, titre avec
    barre accent) et des lignes (`SettingsRow` : libellé + description/défaut en petit
    gris sous le libellé, contrôle à droite, séparateur fin) ;
  - les anciennes colonnes / légendes L1-R1 / « (Défaut) » / badges sont supprimées ;
    le défaut apparaît en description (`Défaut : …`) sous chaque libellé ;
  - onglet Clés : carte unique centrée à gauche + aperçu DualSense à droite, grille
    3 colonnes (2 si largeur < 1000 px), mêmes handlers clavier et capture de touche ;
  - onglet Consoles : bouton « Enregistrer une nouvelle console » en haut à droite,
    lignes style carte (badge PS5/PS4, nom, mac, interrupteur Connexion automatique,
    bouton Supprimer), mêmes handlers clavier et confirmation ;
  - onglet Flux : le focus d'arrivée est désormais sur `latencyPresetCombo` (haut de
    page) au lieu de `consoleSelection`, pour que l'onglet s'ouvre en haut ; le reste
    de la grille Qualité du flux est inchangé ;
  - dialogue « À propos de Replay » restylé avec les tokens du thème (mêmes textes,
    mêmes états `Chiaki.updater`).
- **Traductions** : 24 nouvelles chaînes source EN (titres de cartes, « Default: %1 »,
  « On », etc.) traduites en FR dans `replay_fr.ts` via `fill-games-ts.py`
  (`OVERRIDES`), `lupdate` + `lrelease` → **745 actives, 0 non terminée**
  (`replay_fr.qm` régénéré). En dev avec l'ancien binaire, ces nouvelles chaînes
  s'affichent encore en anglais tant qu'un nouveau build n'est pas installé.
- **Vérifications** : rendu des 9 onglets contrôlé en dev par captures (aucune erreur
  QML), popup de liste déroulante, dialogue À propos, dialogue Profils, capture de
  touche (surlignage DualSense) testés à la souris. **Pas de nouveau build/release
  publié** : le `.qm` et les nouveaux fichiers `qml.qrc` nécessitent un prochain build
  GitHub Actions (déclenché uniquement à la demande de l'utilisateur).
- **Défilement (correctif `002715da` + suite)** : les `Flickable` des 9 onglets sont
  désormais centrés (largeur max 1072 px) pour que la barre de défilement soit collée
  aux cartes et non au bord de la fenêtre ; barre stylée `SettingsScrollBar` (6 px,
  visible dès que la page déborde) ; handler `SettingsWheel` (molette + trackpad,
  `contentY` borné) ajouté sur chaque `Flickable` pour défiler même quand le curseur
  est au-dessus d'un contrôle ; largeur des cartes unifiée à 1040 px max. Vérifié en
  dev : barre visible sur Général et Flux, glisser de la barre et du contenu OK.
- **Molette souris (cause racine trouvée)** : `QmlMainWindow` (la fenêtre native)
  héberge un `QQuickWindow` hors écran via `QQuickRenderControl` ; `QmlMainWindow::event()`
  transférait à `quick_window` les évènements souris/clavier/tactile mais **pas
  `QEvent::Wheel`**. La molette n'atteignait donc jamais le QML (dans aucun écran, et
  les injections de test ne passaient pas non plus). Correctif :
  `case QEvent::Wheel: QGuiApplication::sendEvent(quick_window, event); break;` dans
  `gui/src/qmlmainwindow.cpp`. **Ce correctif est en C++ : il nécessite un nouveau
  build (l'ancien `chiaki.exe` utilisé en dev avec `REPLAY_QML_DIR` ne l'a pas).**
  `SettingsScrollBar` passé en `ScrollBar.AlwaysOn` (avec `visible` lié au débordement)
  pour que la barre reste affichée en permanence quand la page déborde (avant elle
  disparaissait après le défilement en `AsNeeded`).
- **Onglet Flux réordonné** : cartes dans l'ordre Latence → Qualité du flux → Réglage
  fin (avant : Latence → Réglage fin → Qualité du flux). `lastInFocusChain` déplacé
  des contrôles de Qualité du flux vers le dernier champ de Réglage fin
  (`inputPollIntervalMs`) pour que la chaîne clavier descende bien jusqu'en bas ;
  `firstInFocusChain` reste sur `latencyPresetCombo`. Onglet « Clés » renommé
  « Touches » en FR (`8e97e9d7`).
- **Build release Windows cassé le 18/12/2026 (MSYS2)** : le dépôt MSYS2 `mingw64`
  (MSVCRT) n'a plus `fftw`, `protobuf` ni `qt6-declarative` (passés en `ucrt64`
  uniquement). Le job Windows de `build-replay-release.yml` est migré de
  `msystem: mingw64` à `msystem: UCRT64` avec chemins `/ucrt64`
  (`build-libplacebo-windows.sh` utilise désormais `${MSYSTEM_PREFIX:-/mingw64}`).
  Les workflows upstream `build-msys2*.yml` restent en mingw64 (non modifiés).

## 21. Correctif faux « Mise à jour 1.10.1 disponible » (20/12/2026)

- **Symptôme** : le build `replay-1.10.1-a64bd0c4` (pourtant à jour) affichait le badge
  « Mise à jour 1.10.1 disponible ».
- **Cause** : dans le checkout CI (peu profond), `git rev-parse --short HEAD` produit
  `a64bd0c` (7 caractères) alors que le tag `replay-1.10.1-a64bd0c4` porte un SHA de
  8 caractères. `updatemanager.cpp` comparait les chaînes telles quelles → `rebuild`
  vrai. De plus, la boucle continuait après le tag courant et tombait sur l'ancien
  rebuild `replay-1.10.1-8a786af1`, proposé à tort.
- **Correctif** (`gui/src/updatemanager.cpp`, `CMakeLists.txt`) :
  - `sameCommitSha()` compare les SHA courts comme préfixes (7–40 hex, insensible à la
    casse) au lieu d'une égalité stricte ;
  - seul le **premier** tag de la version courante (le plus récent, liste GitHub triée
    du plus récent au plus ancien) peut être un rebuild ; les rebuilds plus anciens de
    la même version sont ignorés ;
  - `CMakeLists.txt` embarque `git rev-parse --short=8 HEAD` pour coller au format des
    tags de release. Le correctif de comparaison reste nécessaire pour les builds déjà
    publiés.
- Vérifié par simulation sur la liste réelle des releases : build 1.10.1 `a64bd0c`/`a64bd0c4`
  → aucune mise à jour ; ancien build `8a786af1` ou autre SHA → mise à jour proposée.
- **Pas de nouveau build/release publié** : le correctif est en C++, il faudra un
  prochain build GitHub Actions pour que le badge disparaisse dans l'app installée.

## 22. Correctifs d'audit P0/P1 (20/12/2026, non buildés)

- **Contraste / thème** : accent `#2A67DA` (texte blanc 5,18:1), survol `#2B6FE6`
  (4,65:1), appui `#245FD1`, `textFaint` `#788CA4` (≥ 4,5:1 sur `surfaceActive`) ;
  `Theme.qml`, `Main.qml`, `qtquickcontrols2.conf` et `DialogView.qml` (couleurs codées
  en dur remplacées par les tokens) alignés.
- **Presets de latence** (`settings.cpp`, `qmlsettings.cpp`, `SettingsDialog.qml`) :
  - `Balanced` devient le défaut et correspond exactement aux défauts réels des getters
    (IDR FEC false, deband true, placebo HighQuality, décodeur matériel `auto`, etc.) ;
    `Low`/`Ultra Low` gardent les réglages agressifs (IDR FEC true, deband false, Fast) ;
  - entrées invalides rejetées/bornées côté C++ (`latencyPreset`, `applyLatencyPreset`,
    `avReorderTimeoutUs`, `audioJitterPrefill`, `audioJitterBufferSize`, `idrRetryIntervalMs`,
    `congestionControlIntervalMs`, `inputPollIntervalMs`, `packetLossReportedMax`) ;
  - toute modification manuelle d'un réglage géré bascule réellement le preset sur
    `Custom` (persisté) ; `QmlSettings::bulkRefreshActive` évite qu'un import/refresh
    global ne fasse croire à une modification manuelle ;
  - champs de réglage fin : validation (`error` rouge), retour à la valeur réelle si
    invalide, Entrée/Échap valident (`ReplayTextField` émet `editingFinished()`), textes
    « frames »/« %1 frames » traduits.
- **PSN** (`qmlbackend.cpp/.h`, `psntoken.cpp/.h`, `Main.qml`, `MainView.qml`) :
  - `refreshPsnTokenInternal(force)` : un seul refresh à la fois, `forceRefreshPsnToken()`
    pour les 401/403 et le bouton Actualiser PSN, priorité au refresh forcé si une requête
    est déjà en cours ; échec → signal `psnRefreshFailed` → toast (sauf si
    `psnCredsExpired` a déjà vidé les jetons) ; `refreshPsnKeys()` notifie QML après succès ;
  - `PSNToken` : une réponse 200 sans `access_token` n'écrase plus les jetons et émet
    `PSNTokenError` ; un refresh token absent de la réponse de rafraîchissement conserve
    l'ancien ;
  - `autoRegister()` signale l'absence de session PSN ou l'échec de refresh au lieu d'un
    retour silencieux ;
  - sonde d'hôte : socket non lié = erreur `bind` (message FR dans `ManualHostDialog`),
    datagrammes ignorés s'ils ne viennent pas de l'adresse interrogée ;
  - locale PSN alignée sur `Chiaki.window.resolvedLanguage` (FR/fr-FR/FR/fr uniquement
    si l'interface est en français, sinon US/en-US/en) ;
  - pochettes Store : chaque jeu porte une URL principale (langue de l'interface) et une
    URL de secours pour l'autre région (FR ↔ US) ; `GameCover` réessaie automatiquement
    en cas d'erreur de chargement (404), car les catalogues FR et US n'ont pas les mêmes
    visuels ;
  - présence rafraîchie toutes les 120 s au lieu de 45 s et mise en pause pendant une
    session ; `formatLastSeen` utilise des jours calendaires UTC.
- **Mise à jour intégrée** (`updatemanager.cpp/.h`) :
  - ignore les releases `draft`, `prerelease` et les tags à suffixe pré-version (`-rc`, `+`) ;
    `compareVersions` classe les pré-versions sous la version finale ;
  - `last_check` n'est enregistré qu'après une réponse GitHub valide (retente au prochain
    lancement si hors ligne) ; pas de vérification si téléchargement en cours/terminé ;
  - téléchargement : échec d'écriture, taille incomplète et sha256 invalide rejetés
    (digest accepté seulement si 64 hex) ;
  - AppImage : échec de relance → rollback + nettoyage ; ancien binaire et copie
    téléchargée supprimés après succès ;
  - installateur Inno Setup : échec de lancement signalé ;
  - zip portable Windows : script `.bat` réécrit (chemins `set "..."` avec `%` doublé,
    attente par PID 60 s max, vérification `tar`, sauvegarde/déplacement du dossier avec
    rollback, relance de l'app, log `%TEMP%\replay-update.log`, lancement depuis le dossier
    temp via `QProcess::startDetached()`) ; testé sur chemins avec espaces, `&`, `%`, `^`,
    parenthèses : succès et zip corrompu (version actuelle conservée) OK.
- **Marque Replay** : dialogues de repli Vulkan, nom par défaut du raccourci Steam,
  statuts PSN, export de profils (`replay-<profil>`, `replay-placebo`), noms de fenêtre
  (`Replay`, `Replay: <profil>`).
- **Traductions** : `replay_fr.ts` régénéré + 14 nouvelles entrées traduites → **839 actives,
  0 non traduite, 0 non terminée** ; `replay_fr.qm` recompilé (100 008 octets). Le seul
  « chiaki-ng » restant dans les chaînes actives est le crédit « Built on chiaki-ng… ».
  `scripts/replay-update-translations.sh` : mode `--check`, refus de compiler si
  `type="unfinished"` (liste des entrées), vérification de sortie `lrelease`, comparaison
  du `.qm` généré.
- **Workflow release** (`.github/workflows/build-replay-release.yml`, aucun workflow lancé) :
  `concurrency`, job Windows après `appimage_x64` (`needs`) pour éviter la course sur la
  release, vérification `type="unfinished"` du TS, suppression de l'env mort
  `LIBPLACEBO_VERSION`, accents dans les notes de release.
- **Vérifications sans compilation locale** : `qmllint` (9 fichiers QML modifiés : aucune
  erreur de syntaxe), `bash -n` sur le script, `--check` traduction OK, comparaison TS
  HEAD → nouveau (6 entrées remplacées par le rebranding, 0 traduction perdue), tests du
  `.bat` et des comparaisons de versions par script. **Le C++ n'a pas pu être compilé sur
  ce PC** : un build CI est nécessaire pour valider et installer ces correctifs.
- **Limites connues** : l'icône `.ico/.icns` reste `chiaking.ico` ; les profils existants
  sans clé `settings/latency_preset` (ou enregistrés « balanced » avec l'ancien code
  agressif) affichent « Balanced (defaults) » sans réappliquer les valeurs tant que
  l'utilisateur ne resélectionne pas le preset ; tests réels PSN/PS5 à refaire avec une
  console en ligne.

## 23. Optimisation de la latence + release 1.10.3 (23/12/2026)

- **Diagnostic (logs session 1.10.2)** : session en **720p / 30 fps** (profil PSN),
  décodage **logiciel** (`hw_decoder=""` enregistré par l'ancienne entrée « None »),
  pacing de présentation payé avant chaque frame directe, polling manette 4 ms sur
  timers Windows non précis (~15,6 ms par défaut). Aucun blocage manette côté envoi.
- **Correctifs commit `f51dc371`** (buildés et validés dans `replay-1.10.3-abf0a8b6`) :
  - `qmlmainwindow.cpp` : en mode `bypass_frame_queue` (frame directe), plus de pause
    `throttleFramePresentation(paced_interval_s)` avant soumission (chemin normal et swap
    différé) ; `throttleFramePresentation(0.0)` désarme le pacer.
  - `settings.cpp` / `qmlbackend.cpp` / `SettingsDialog.qml` : valeur vide ou `auto` →
    sélection automatique du décodeur matériel (`d3d11va` sur Windows/OpenGL) ; `none` →
    décodage logiciel explicite ; premier choix du combo enregistre `none`.
  - polling manette par défaut **2 ms** (`settings.h`, preset Balanced, hint UI) ;
  - `controllermanager.cpp` et `streamsession.cpp` : `Qt::PreciseTimer` sur le timer SDL
    et le poll Setsu ;
  - `main.cpp` : `timeBeginPeriod(1)` au démarrage via `winmm.dll` chargé dynamiquement
    (résolution timers Windows 1 ms pour tout le processus).
- **Release** : `replay-1.10.3-abf0a8b6` (tag `replay-1.10.3-abf0a8b6`, commit
  `abf0a8b6` = `f51dc371` + bump 1.10.3), workflow `build-replay-release.yml` run
  `51391968512` réussi (AppImage + portable zip + installateur signé). Le zip portable
  correspond au SHA256 de l'asset GitHub. Installé dans
  `replay\chiaki-ng-Win` (1.10.3.0) ; l'ancien dossier 1.10.2 est sauvegardé dans
  `replay\chiaki-ng-Win-backup-a7349fd2`.
- **Réglages registre appliqués** (`HKCU\Software\Chiaki\Chiaki\settings`) :
  `fps_remote_ps5=60`, `resolution_remote_ps5=1080p`, `hw_decoder=auto`,
  `input_poll_interval_ms=2`, `bitrate_remote_ps5=35000`,
  `av_reorder_timeout_us=8000`, `placebo_preset=fast` (reste `render_backend=opengl`,
  `vsync=false`, codec h264). Sauvegarde préalable :
  `C:\Users\Justine\AppData\Local\Temp\opencode\chiaki-settings-backup-before-latency.reg`.
- **Test réel 1.10.3** (PS5-155 via PSN, 18:39:32 → ~18:45) : log
  `chiaki_session_2026-12-23_18-39-03-809809.log` — `Chiaki Version 1.10.3`,
  `Using hardware decoder "d3d11va" with pix_fmt=d3d11`, `Decoder low-latency mode:
  thread_count=1, low_delay=1`, `Switched to profile 0, resolution: 1920x1080`.
  **0** `AVCodec internal buffer is full`, **0** `Takion AV reorder timeout` sur toute
  la session (contre plusieurs en 1.10.2), 61 heartbeats, aucune erreur après le
  démarrage. Seuls messages initiaux normaux : `Failed to push frame` (première frame),
  `Received Session Id is too short` / `Takion dropping data` au handshake.
- **Piège de capture** : pendant une session active, les captures GDI/PrintWindow de la
  fenêtre Replay montrent encore l'accueil (`MainView`) sur **1.10.2 comme 1.10.3** (la
  vidéo est présentée par-dessus / hors capture) ; ce n'est pas une régression 1.10.3.
  Se fier au log de session pour confirmer que le flux tourne.
- **Après test** : Replay 1.10.3 a été relancé sur l'accueil (PID 12244 au moment de la
  passation). `git push main` ne déclenche aucun workflow ; toute nouvelle release exige
  un tag `replay-*` et l'accord explicite de l'utilisateur.

## 24. Correctifs 1.10.4 (progression PSN + overlay + pacing direct-frame) — 24/12/2026

- **Cause du gel à 28 %** : `PsnView.qml` mappait `InitiatingConnection` sur 28 fixe ;
  `Main.qml` bascule vers `StreamView` dès que la session existe ; `StreamView.qml`
  n'affichait qu'un spinner pendant `sessionLoading` (jusqu'à la première frame vidéo).
- **Cause du stutter (session verbose du 23/12 18:55)** : 1080p60, `d3d11va`,
  `pacing_mode=immediate`, 2316/3799 frames avec `swap_call > 8 ms` (max 14,5 ms),
  31 outliers `gui_handoff_outlier_us` 15–46 ms, `swap_to_start_gap` dérivant de 4 à
  28 ms. Le contournement direct-frame de `f51dc371` appelait
  `throttleFramePresentation(0.0)` (pacer désarmé), donc les frames dérivaient hors des
  fenêtres de rafraîchissement.
- **Correctifs (commit `f0362304`)** :
  - `PsnView.qml` : `psnState` / `holepunchStartTime` / `holepunchStartProgress` ; la
    cible de progression rampe de 28 à ~84 % sur 15 s pendant `InitiatingConnection`
    (poignée de main PSN ~17 s), réinitialisée à chaque changement d'état.
  - `StreamView.qml` : `loadingProgress` + `loadingProgressTimer` (100 ms, +0,5/tick)
    pendant `sessionLoading` ; barre de progression + libellé `%1 %` sous les hints ;
    passe à 100 sur `loadingTransitionComplete` ; remis à 0 à chaque session.
  - `qmlmainwindow.cpp` : en mode bypass, `throttleFramePresentation(bypass_interval_s)`
    avec `present_submit_interval_s` (fallback `present_interval_s`) au lieu de `0.0`.
- **Itérations CI** :
  - 4 échecs `Run build script` sur `replay-1.10.4-f0362304` : erreur de compilation réelle
    `'present_interval_s' is not captured` (ligne 7253), pas un problème d'infrastructure.
  - Commit `d54c47d0` : capture de `present_interval_s` dans le lambda + bump version
    1.10.4 ; build CI vert (run `51600719836`), mais l'exe quittait au démarrage :
    `StreamView.qml:206: Cannot assign to non-existent property "preferredHeight"`
    (remplacé par `height: 6`).
  - Commit `39bdc7dc` : build CI vert (run `51604251588`), release
    `replay-1.10.4-39bdc7dc` (AppImage + portable zip + installateur signé).
- **Installation** : portable `chiaki-ng-win_x64-MSYS2-portable-replay-1.10.4-39bdc7dc.zip`
  extrait dans `replay\chiaki-ng-Win` ; l'ancien 1.10.3 est sauvegardé dans
  `replay\chiaki-ng-Win-backup-abf0a8b6`. Démarrage vérifié (fenêtre « Replay » stable,
  aucune erreur QML nouvelle). Reste à valider en session PS5 réelle : progression PSN
  fluide, barre de chargement, stutter disparu (`swap_to_start_gap` stable).

## 25. Correctifs 1.10.5 (stutter décodeur auto + latence frame directe) — 24/12/2026

- **Cause du stutter en `auto`** : avec le renderer OpenGL, `d3d11va` (comme `cuda`)
  ne peut pas être mappé directement par libplacebo ; chaque frame est téléchargée en
  mémoire système via `av_hwframe_transfer_data` (log session 24/12 15:48 :
  « Transferring hardware-decoded frames to software for presentation: d3d11 » puis
  rafales de « AVCodec internal buffer is full »). La télémétrie verbose 1.10.3 montre
  `prepare_frame_us` ≥ 5 ms sur ~95 000 frames (13–18 ms mesurés, incluant l'attente de
  synchro GPU sur la surface décodée), d'où le stutter ; en `none`, décodage CPU sans
  transfert → fluide.
- **Correctif `qmlbackend.cpp`** : sur Windows, `auto` ne sélectionne un décodeur
  matériel que si le renderer n'est pas OpenGL, que `use_zero_copy` est actif et que
  `vulkan` est disponible (mapping zéro-copie). Sinon → décodeur logiciel (log
  « Auto decoder selecting software decoder (no zero-copy hardware path with the
  current renderer) »). Les replis `vulkan → d3d11va` (renderer OpenGL ou échec de
  `vulkanHwDeviceCtx`) sont supprimés pour la même raison. Les choix explicites dans
  les réglages restent inchangés.
- **Correctif latence `qmlmainwindow.cpp`** : en mode frame directe
  (`bypass_frame_queue`), `throttleFramePresentation(0.0)` au lieu de l'intervalle de
  flux. La cible fixe était ancrée à `now + interval`, donc chaque frame était retenue
  ~16,7 ms de plus ET le thread GUI dormait pendant l'attente, retardant le sondage
  manette (timer 2 ms). La frame décodée est maintenant soumise immédiatement.
- **Version** : `CMakeLists.txt` 1.10.5.
- **CI / release** : commit `0d0d609b`, tag `replay-1.10.5-0d0d609b`, run `51610669895`
  vert (AppImage + portable zip + installateur signé).
- **Installation** : portable 1.10.5 extrait dans `replay\chiaki-ng-Win` ; 1.10.4
  sauvegardé dans `replay\chiaki-ng-Win-backup-39bdc7dc`. Démarrage vérifié (PID 6624,
  traduction fr chargée, aucune erreur QML nouvelle). Reste à valider en session PS5
  réelle : `auto` doit journaliser « Auto decoder selecting software decoder… » et
  rester fluide ; latence manette/affichage réduite.
- **Pistes restantes non appliquées** : tampon audio par défaut 9600 octets (~50 ms +
  file de 2×) réductible via le curseur « Taille du tampon audio » (10–25 ms) ;
  intervalle de sondage manette à 1 ms (preset Ultra Low Latency ou réglage manuel) ;
  renderer Vulkan + `auto` pour du zéro-copie matériel si le pilote le permet.

## 26. Replay v1.0.0 — release unique et version 1.0.0 — 24/12/2026

- **Nettoyage des releases** : suppression de `replay-1.10.4-39bdc7dc`,
  `replay-1.10.3-abf0a8b6`, `replay-1.10.2-a7349fd2` (releases + tags distants et
  locaux), puis de `replay-1.10.5-0d0d609b` une fois la v1.0.0 publiée. Les anciens
  tags upstream `v*`/`weekly-canary-*` du fork n'ont pas été touchés.
- **Pourquoi une reconstruction** : l'updater compare le tag de release à
  `CHIAKI_VERSION` compilé dans l'exe. Un tag `v1.0.x` face à un binaire resté en
  1.10.5 aurait bloqué toutes les mises à jour futures (1.10.5 > 1.0.1). Le code est
  identique à 1.10.5 ; seul `CMakeLists.txt` passe à 1.0.0 (`MINOR 0`, `PATCH 0`).
  Le tag `v1.0.0` existait déjà (historique upstream), d'où le tag
  `replay-1.0.0-e8bc81d7` conforme au workflow et au regex de l'updater.
- **CI / release** : commit `e8bc81d7`, run `51615213175` vert, release
  `replay-1.0.0-e8bc81d7` renommée « Replay v1.0.0 », marquée latest, notes dédiées
  v1.0 (AppImage + portable zip + installateur signé).
- **Installation** : portable 1.0.0 extrait dans `replay\chiaki-ng-Win` ; 1.10.5
  sauvegardé dans `replay\chiaki-ng-Win-backup-0d0d609b`. Démarrage vérifié
  (PID 10636, traduction fr chargée, aucune erreur QML nouvelle).
- **Suite** : prochaine version = 1.0.1 dans `CMakeLists.txt`, tag
  `replay-1.0.1-<sha>`, titre de release « Replay v1.0.1 » (éditer le titre/notes
  après le build). L'updater proposera bien 1.0.1 à un binaire 1.0.0.

## 27. Replay v1.0.1 — latence entrée / affichage / audio — 26/12/2026

- **Objectif** : réduire la latence de bout en bout sur PS5 filaire, sans activer le
  décodage matériel (le chemin `d3d11va` + OpenGL avait causé le stutter corrigé en
  1.10.5). Build local MSYS2 `Release` validé avant le CI.
- **Feedback / entrées** (`feedbacksender.c/.h`) : `set_controller_state` envoie
  immédiatement l'état et l'historique depuis le thread appelant (sous `state_mutex`),
  au lieu de réveiller le thread feedback et d'attendre son ordonnancement. Le thread
  feedback ne garde que le rafraîchissement périodique (200 ms) et les renvois de fin
  d'historique ; priorité Windows `HIGHEST`.
- **Thread Takion** (`takion.c`) : priorité Windows `ABOVE_NORMAL` pour la réception,
  le déchiffrement et le demux AV ; marquage DSCP EF (46, `IP_TOS=0xB8`) sur le socket
  UDP de feedback/contrôle (avertissement non bloquant si le système le refuse).
- **Vidéo mode frame direct** (`qmlbackend.cpp`, `qmlmainwindow.cpp/.h`) : la frame
  décodée est déposée directement dans `direct_pending_frame` depuis le thread de
  décodage (mutex dédié, atomiques) puis `scheduleUpdate(true)` réveille le thread GUI
  une seule fois ; suppression d'un saut de file d'événements. `startup_warmup_frame_active`
  passe en `std::atomic<bool>`.
- **Audio** (`audioreceiver.c`, `streamsession.cpp`, `settings.cpp/.h`,
  `SettingsDialog.qml`) : tampon par défaut 4800 octets (~25 ms au lieu de 50 ms),
  cible de file de sortie à 1,5× le tampon (au lieu de 2×), jitter par défaut 2/6
  trames (au lieu de 3/8). Curseur « Taille du tampon audio » en pas de 5 ms
  (10–100 ms) pour afficher correctement 25 ms ; hints QML mis à jour (1 ms, 25 ms,
  2/6 trames).
- **Sondage manette** : défaut 1 ms (au lieu de 2 ms) dans `settings.h/.cpp` et les
  presets Équilibré / Faible latence. Migration des réglages `SETTINGS_VERSION 3` :
  seules les configs dont `input_poll_interval_ms` valait exactement 2 (ancien défaut)
  passent à 1 ; les autres valeurs explicites restent intactes. Vérifié sur le registre
  réel : `version=3`, `input_poll_interval_ms=1`, valeurs personnalisées conservées.
- **Validation locale** : build `chiaki` et `chiaki-unit` verts (GCC 16.2.0, CMake/Ninja,
  Qt 6.12.1) ; `chiaki-unit` : **122/122 tests réussis**, 1 skip attendu
  (`/chiaki/takion/send_after_receive_error`). Catalogue FR : `--check` OK, 839 chaînes
  finies, 0 `unfinished`. Exe 1.0.1 lancé : titre « Replay », version 1.0.1.0, aucune
  erreur QML nouvelle ; captures des réglages Flux et Audio/Wi-Fi confirmant les hints
  et valeurs (1 ms, 25 ms, 2/6 trames).
- **Limite de validation** : PS5-155 injoignable sur 9295/9296/9303 au moment du test
  (WOL envoyé sur ports 9 et 987 sans réveil) ; la session de jeu réelle reste donc à
  vérifier PS5 allumée (fluidité, absence de gaps audio, log Takion DSCP EF).
- **CI / release** : commit `effc29bc`, tag `replay-1.0.1-effc29bc`, run
  `51998964651` **vert** (jobs AppImage x86_64 et Windows x64 : portable zip +
  installateur signé, publiés le 26/12/2026 19:49 UTC). Release publiée avec le
  titre **« Replay v1.0.1 »** (Latest, non draft, non prerelease) ; le workflow ne
  définissant pas `name`, le titre a été fixé après coup via
  `gh release edit replay-1.0.1-effc29bc -R TheXyL0X/chiaki-ng --title "Replay v1.0.1"`.
  Assets vérifiés par téléchargement :
  - `chiaki-ng-windows-installer.exe` — 84 075 736 octets,
    SHA256 `42bf0743b2a0e8aa7069bcc8ee1fc20e9e5b50d44703ae42de99b371efde18c1`,
    signature Authenticode valide (`CN=Replay Dev Signing, O=Replay, C=FR`).
  - `chiaki-ng-win_x64-MSYS2-portable-replay-1.0.1-effc29bc.zip` — 121 761 108 octets,
    SHA256 `0315fbaec2ed7b0156cc1fcb57d637425cdbfc6e8696b2d215e71ceb51bd6078`,
    archive valide (1 569 entrées, `chiaki.exe` présent).
  - `chiaki-ng.AppImage_x86_64` — 162 806 264 octets,
    SHA256 `cbd4912c7011c03625de53888bd42e2e4b8a87638faaaa8796c5c0ab245a61eb`.
  - **Reste à valider PS5 allumée** : session réelle (feedback immédiat, DSCP EF
    dans le log Takion, audio 25 ms sans gaps, fluidité mode frame direct).

## 28. Replay v1.0.2 - correction régression latence / D-pad de la 1.0.1 - 27/12/2026

- **Symptôme signalé en session PS5 réelle 1.0.1** : « j'ai un input lag de malade
  et en plus si j'appuie une seule fois sur la flèche de droite ça va tout à droite.. ».
- **Cause** : en 1.0.1, `set_controller_state` envoyait le feedback (chiffrement +
  UDP) de façon synchrone sur le thread appelant. Le thread GUI (sondage SDL toutes
  les 1 ms) appelait `SendFeedbackState()` sur `StateChanged` ; le relâchement du
  bouton restait bloqué dans la file SDL pendant l'envoi et l'état « appuyé » était
  renvoyé en boucle, d'où un appui bref transformé en maintien (D-pad jusqu'au bout)
  et une latence excessive. Les priorités `THREAD_PRIORITY_HIGHEST` (feedback) et
  `ABOVE_NORMAL` (Takion) ajoutées en 1.0.1 pouvaient affamer le thread GUI, et le
  sondage à 1 ms saturait la boucle d'événements.
- **Correction** :
  - `feedbacksender.c/.h` restaurés à l'identique de la 1.0.0 (avant `effc29bc`) :
    l'envoi redevient la tâche du thread feedback dédié.
  - `takion.c` : suppression de l'élévation de priorité Windows ; DSCP EF conservé.
  - Sondage manette : défaut ramené à 2 ms ; `SETTINGS_VERSION 4`, migration des
    configs issues de la v3 (1.0.1) qui avaient `input_poll_interval_ms=1` → 2 ;
    les autres valeurs explicites et les configs antérieures restent intactes ;
    presets Équilibré / Faible latence à 2 ms.
  - Conservés : audio 4800 octets / jitter 2-6 trames / drain 1,5×, DSCP EF, mode
    frame direct.
- **Validation locale** : build `chiaki` + `chiaki-unit` Release verts (GCC 16.2.0,
  CMake/Ninja, Qt 6.12.1) ; `chiaki-unit` 122/122 + 1 skip attendu ; catalogue FR
  `--check` OK (839 chaînes finies, 0 `unfinished`) ; au lancement migration
  vérifiée (`version=4`, `input_poll_interval_ms=2`), UI « Replay · 1.0.2 ».
  Test en cours dans `replay\chiaki-ng-Win` avec le `chiaki.exe` local 1.0.2
  (ancien exe officiel conservé `chiaki-1.0.1-official.exe`).
- **Reste à valider** : session PS5 réelle (appui bref flèche droite, latence
  globale). Après déconnexion la PS5 répond au ping mais 9295/9296/9303 sont en
  timeout : réveiller la console puis cliquer « Jouer ». Ne pas taguer ni publier
  avant validation réelle et accord.

## 29. Replay 1.0.2 - vraie cause de la régression D-pad / latence (thread GUI affamé) - 27/12/2026

- **Constat après la section 28** : la restauration du feedback 1.0.0 et du sondage
  à 2 ms n'a pas corrigé le symptôme en session réelle (flèche droite qui part au
  bout, latence sévère). Le code d'entrée et de feedback étant identique à la 1.0.0,
  le suspect restant était le chemin d'affichage « frame direct » introduit en 1.0.1.
- **Preuve par mesure** : build local 1.0.2 instrumenté (DIAG `sdl_dpad`,
  `stream_dpad`, `fb_set_buttons`, `gui_poll_gap`, `gui_update_slow`,
  `gui_render_slow`) comparé à un espion Windows indépendant `winmm`
  (`joyGetPosEx` toutes les 1 ms, processus séparé).
  - Test du 27/12 à 02:03 : la manette a réellement donné 3 appuis courts sur la
    droite (`02:03:26.271`, `26.843`, `27.245`, relâchés en ~200 ms, vus par
    l'espion). Replay n'en a reçu **aucun**. Il n'a repris la main qu'à `28.445`
    pour un appui « bas », puis plus rien pendant **4,955 s** : relâchement vu à
    `33.400` alors que l'espion voyait le dernier relâchement à `31.432`.
  - Le PC, le câble USB, la manette (DualShock 4 v2) et le feedback n'étaient pas
    en cause : c'est le thread GUI de Replay qui ne tournait plus pendant plusieurs
    secondes, donc le timer SDL (2 ms) ne dépilait plus les événements. Le
    relâchement partait en retard, la PS5 croyait la croix maintenue et répétait
    la direction jusqu'au bout.
- **Cause racine** : dans `QmlMainWindow::presentFrame()`, chemin `bypass_frame_queue`,
  la 1.0.1 appelait `scheduleUpdate(true, UpdateRequestReason::PendingFrame)` depuis
  le thread décodeur. Avec `force=true`, `scheduleUpdate()` court-circuite le
  regroupement `update_pending` et chaque frame décodée poste un `update()`
  inconditionnel sur le thread GUI. Dès que le rendu prend du retard (décodage
  logiciel 1080p60), ces rendus s'empilent, saturent le thread GUI et affament le
  timer SDL pendant des secondes (cercle vicieux : plus de frames → plus d'updates
  en attente).
- **Correction** : `presentFrame()` garde le dépôt direct de la frame dans
  `direct_pending_frame` depuis le thread décodeur, mais appelle désormais
  `scheduleUpdate(false, UpdateRequestReason::PendingFrame)`. Le regroupement
  `update_pending` est rétabli : seule la dernière frame en attente déclenche un
  rendu. Aucun autre changement de code par rapport à `b8e72f03` (diags temporaires
  retirés, `qmlbackend.cpp`, `qmlmainwindow.h`, audio, DSCP, réglages inchangés).
- **Validation en session réelle** (build local instrumenté 1.0.2.0, PS5-155,
  DualShock 4 USB, GTA VI, session `chiaki_session_2026-12-27_12-00-41-528528.log`
  de 12:00:41 à 14:31:19) : l'espion `winmm` actif de 12:00 à 12:26 a relevé
  67 paires appui/relâchement D-pad ; les événements SDL de Replay sont alignés
  à ~2–15 ms près, avec des durées d'appui normales (130–200 ms). Sur les ~4 h de
  session, la télémétrie GUI ne montre que 2 ralentissements au démarrage
  (233 ms et 315 ms) et 1 seul pic isolé de 193 ms à 13:01:04, aucun gel
  multi-seconde. Retour utilisateur : « c'est mieux maintenant ! ». Le journal
  contient par ailleurs des pertes réseau (`Missing unit`, frames corrompues) sur
  la longue session, sans lien avec ce bug d'entrée.
- **Validation locale finale** : diagnostics retirés, build Release `chiaki` +
  `chiaki-unit` vert, `chiaki-unit` 122/122 + 1 skip attendu. Exe 1.0.2.0 propre
  copié dans `replay\chiaki-ng-Win` ; aucun texte QML/chaîne modifié (catalogue FR
  inchangé). **1.0.2 non taguée ni publiée** : accord explicite requis pour le tag
  et la release ; le push de `main` ne déclenche pas de workflow.
