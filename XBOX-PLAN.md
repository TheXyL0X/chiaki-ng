# XBOX-PLAN.md — Cadrage : ajouter le streaming Xbox à Replay

> **Statut : proposition de cadrage (18/12/2026).** Aucune ligne de code Xbox n'existe.
> À lire avec `HANDOFF.md` (architecture actuelle, conventions, pièges).
> Répond à la question : « peut-on contrôler sa Xbox depuis Replay ? »

## 1. Réponse courte

- **Oui, techniquement faisable.** Le streaming local Xbox (protocole **SmartGlass + canal
  Nano**) est documenté publiquement (OpenXbox) et déjà implémenté par plusieurs clients
  libres (dont Greenlight, MIT ; XStreaming, AGPL-3.0).
- **Mais ce n'est pas une extension de chiaki-ng** : c'est un **second backend** complet.
  L'authentification, le protocole, l'appairage, les canaux vidéo/audio/entrée n'ont rien
  à voir avec Sony. Seuls le décodage, le rendu, l'audio SDL2, la manette et toute l'UI
  sont mutualisables.
- **Contraintes à assumer** : aucune API officielle (Microsoft peut casser le protocole),
  reverse engineering interdit par les CGU Microsoft (risque de bannissement faible mais
  réel, comme côté Sony avec chiaki), **et pas de test possible sans matériel** → prévoir
  un harnais de simulation + des bêta-testeurs (§6).
- **Principe de non-régression** : `lib/src/` (le moteur Sony) et `cli/` ne sont **pas
  touchés**. Tout le nouveau code vit dans une nouvelle cible `lib/xbox/`.

## 2. Périmètre

| Dans le périmètre (v1) | Hors périmètre (v1) |
|---|---|
| Streaming **local** depuis une Xbox One / Series à la maison | **xCloud / Cloud Gaming** (Nano v3 sur WebRTC, DRM, CGU plus hostiles) — décision séparée |
| Connexion du compte **Microsoft** (OAuth) → gamertag | Toute API officielle Xbox (il n'y en a pas) |
| Découverte sur le LAN + **réveil** de la console | Capture, téléchargements, gestion de la console |
| **Appairage par code** à 6 caractères affiché sur la TV (une fois) | Appairage par PIN sans code (impossible : c'est le code de la console) |
| Vidéo 1080p60 (H.264/HEVC selon la console) + audio + manette | HDR, 4K, 1440p (hors protocole home streaming) |
| Liste des titres **récents / installés** | Bibliothèque complète avec jaquettes (pas d'équivalent de l'API PSN) |

Règles de marque : « Xbox » n'est utilisé que comme **badge factuel** ; mention « non
affilié à Microsoft » obligatoire (À propos + réglages). Aucune reprise de code, logo ou
asset PXPlay / Sony ; aucun code non permissif.

## 3. Références libres

| Référence | Langage | Licence | Ce qu'on en tire |
|---|---|---|---|
| [openxbox.org/smartglass-documentation](https://openxbox.org/smartglass-documentation/) | doc | — | Spécification SmartGlass (UDP 5050), crypto, messages, canaux, Nano v1/v2 |
| [xbox-smartglass-core-python](https://github.com/OpenXbox/xbox-smartglass-core-python) | Python | MIT | Port de référence le plus lisible du protocole |
| [Greenlight](https://github.com/unknownskl/greenlight) (+ `xbox-xcloud-player`) | TS/Electron | MIT | Produit complet, UX et flux d'appairage de référence |
| [XStreaming](https://github.com/Geocld/XStreaming) | TS | AGPL-3.0 | Même famille de licence que Replay, utile pour vérifier un point |
| [iGreenLight](https://github.com/andreencar/iGreenLight) | Swift | MIT | Variante native, lecture croisée |

Tout est **réécrit proprement en C++** d'après la documentation ; attribution dans les
en-têtes de `lib/xbox/` et page À propos. Aucune dépendance runtime à ces projets.

## 4. Architecture cible

### 4.1 Principe

```
QML (MainView, cartes console, dialogues, Réglages)
        │  mêmes objets / signaux qu'aujourd'hui
   QmlBackend  ──  StreamSession (gui/src/streamsession.cpp)  ← façade à 2 implémentations
        ├── ChiakiSession (inchangé)  ──  lib/ chiaki (takion, rpcrypt, senkusha, PSN…)
        └── XboxSession  (nouveau)    ──  lib/xbox/  (nouvelle cible CMake chiaki-xbox-lib)
```

- `gui/src/streamsession.cpp` émet déjà des signaux Qt (frames, audio, état, log) que QML
  consomme : `XboxSession` produira **les mêmes signaux**, le HUD, l'overlay et le rendu
  actuels ne changent pas.
- Nouvelle bibliothèque statique `chiaki-xbox-lib` (C++17) dans `lib/xbox/`, liée par
  `gui/` ; ajoutée aux deux workflows de release (Linux + MSYS2).

### 4.2 Modèle de données (`gui/include/host.h`, `qmlsettings.h`)

- `Host` : ajouter `platform` (`PlayStation` | `Xbox`), `xbox_id` (identifiant SmartGlass),
  `xbox_address`, `xbox_name`, `xbox_model` (One / One S / Series X|S).
  Champ `platform` **optionnel** dans le JSON → les consoles existantes restent
  PlayStation (rétrocompatibilité).
- `Settings` : jeton PSN actuel inchangé ; nouveau bloc **compte Xbox** (gamertag, xuid,
  userhash, tokens MS/XSTS) stocké **séparément et chiffré** (§4.3).
- Console par défaut : inchangée si aucune Xbox enregistrée.

### 4.3 Composants de `lib/xbox/`

| Module | Rôle |
|---|---|
| `auth/` | OAuth 2.0 Microsoft : **authorization code + PKCE** dans le navigateur système (repli : device code flow), puis échange Xbox Live → `userhash` + `XSTS`. Refresh silencieux. Testable **sans Xbox** (parle à Microsoft). |
| `securestore/` | Tokens MS + certificats d'appairage : **DPAPI** (Windows), **Keychain** (macOS), **libsecret** (Linux). Jamais dans `settings.json`, jamais dans les logs. |
| `smartglass/` | Temps réel sur **UDP 5050** : discovery en clair → connect chiffré (ECDH + MAC) → local join → ack → canaux (input, broadcast, control) ; paquets `0xD00D` (JSON), heartbeats. Réveil de la console (power on). |
| `nano/` | Canaux vidéo/audio/entrée sur **ports dynamiques négociés via SmartGlass** : handshake, réassemblage des trames, horodatage, contrôle de flux. |
| `session` | Machine d'états : `Idle → Discover → Pair → Connect → Stream → Stop`, remontée des frames/audio par callbacks. |
| `titles/` | Titres récents / installés remontés par la console. |

### 4.4 Réutilisation rendu / audio / manette

- `lib/src/ffmpegdecoder.c` (H.264/HEVC), `frameprocessor`, SDL2 audio, `qmlcontroller`,
  `controllermanager`, `sdinputcontext` : **réutilisés tels quels**.
- `XboxSession` alimente le même pipeline de frames que `ChiakiSession` ; l'overlay de
  stats (latence, FPS, perte de paquets) reste branché.
- La manette est envoyée sur le canal d'entrée Nano avec le même mapping SDL que
  PlayStation.

### 4.5 UI / QML

- **« Ajouter une console »** : sélecteur de plateforme **PlayStation / Xbox** en tête ;
  formulaire IP commun. La sonde SRCH actuelle reste pour PlayStation ; on ajoute une
  sonde SmartGlass (UDP 5050, unicast) pour Xbox → même ligne d'état :
  « Console détectée : Xbox Series X · Ma Xbox (en veille) ».
- **Dialogue d'appairage Xbox** : saisie du **code à 6 caractères** affiché sur l'écran de
  la console + message d'attente. Une seule fois par console.
- **Carte console** : badge plateforme discret ; boutons identiques (Jouer / Lancer) ;
  statut local (en ligne / veille / hors ligne) via SmartGlass — pas de « vu il y a X
  jours » fiable côté Xbox.
- **Lanceur Xbox** : titres récents / installés. Pas d'équivalent de l'API PSN pour les
  jaquettes → vignette typographique si aucune icône fournie par la console. Lancement
  direct d'un titre **à valider** en phase 4 : Microsoft a retiré le lancement par TitleID
  du protocole en 2019 ; sinon la carte renvoie vers l'accueil de la console.
- **Réglages** : carte « Compte Xbox » (se connecter / se déconnecter, suppression des
  tokens).
- **i18n** : nouvelles chaînes en français source + complétées dans `replay_fr.ts`
  (catalogue actuel : 757 actives → à compléter, 0 non traduite obligatoire).

## 5. Découpage en phases

| Phase | Contenu | Livrable vérifiable | Effort | Xbox physique ? |
|---|---|---|---|---|
| **P0 — Socle** | Champ `platform`, interface de session abstraite, `securestore`, harnais `mock console`, sélecteur de plateforme dans l'UI | Build CI vert, tests unitaires, UI visible en dev | 3–5 j | Non |
| **P1 — Auth + découverte** | OAuth Microsoft réel, parseurs SmartGlass, sonde UDP 5050 | Gamertag affiché dans Réglages ; console détectée si allumée (mock sinon) | 5–8 j | Non pour le code, oui pour valider |
| **P2 — Appairage** | Code 6 caractères, ECDH, canaux, heartbeats, réveil | Console appairée listée dans Replay, réveil OK | 5–8 j | **Oui** (validation) |
| **P3 — Nano + vidéo** | Handshake Nano, canal vidéo seul | Image de la Xbox dans Replay | 5–10 j | **Oui** |
| **P4 — Audio + entrée** | Canaux audio et manette, premier jeu jouable | Session jouable 10 min+ | 5–10 j | **Oui** |
| **P5 — Finition** | Reconnexion, latence/overlay, réglages, i18n, mode dégradé, pré-release bêta | Release pré-release « Xbox bêta » | 5–10 j | **Oui** |

Ordre de grandeur : **MVP jouable ≈ 4–6 semaines** de travail effectif, **finition +2–4
semaines**, hors disponibilité matériel / retours bêta. La partie PlayStation n'est jamais
exposée : développement sur une branche `xbox`, fusion uniquement après P4 validée.

## 6. Tester sans posséder de Xbox

1. **Harnais `mock console`** (serveur SmartGlass/Nano factice écrit d'après la doc
   OpenXbox) : rejoue discovery → connect → appairage → nano → trames vidéo d'exemple. Tourne
   en CI Linux (`ctest`) à chaque push. Couvre crypto, parseurs et machine d'états
   (≈ 80 % du code) — ne valide ni le timing réel ni les variantes de firmware.
2. **Matériel d'occasion minimal** : une **Xbox One S ≈ 60–120 €** suffit — même protocole
   SmartGlass/Nano que les Series. Aucun abonnement requis. C'est le seul moyen de valider
   P2–P4 réellement.
3. **Bêta-testeurs** : branche `xbox` + build pré-release + appel dans les notes de
   release / GitHub Discussions ; journal de session exportable (comme les logs chiaki)
   pour diagnostiquer à distance.
4. **Ce qui n'aide pas** : xCloud (Nano v3 sur WebRTC, autre chemin — seule l'auth
   Microsoft est commune) ; pas d'émulateur Xbox. La PS5 ne peut pas servir de cobaye.
5. **Règle** : aucune fonction Xbox n'est annoncée « stable » sans au moins un retour réel
   positif (appairage + 10 min de jeu) sur matériel.

## 7. Risques et parades

| Risque | Impact | Parade |
|---|---|---|
| Microsoft casse le protocole | Streaming HS | Protocole isolé dans `lib/xbox/`, veille sur Greenlight amont, versionnage des erreurs |
| CGU Microsoft / bannissement du compte | Risque utilisateur | Avertissement clair avant connexion du compte, opt-in explicite, documentation |
| Fuite des tokens MS | Compte compromis | `securestore` OS uniquement, jamais dans `settings.json` ni les logs |
| Latence Xbox inconnue | Promesse « latence minimale » | Mesurer avec le HUD existant, publier les chiffres, ne rien promettre d'avance |
| Licence | Contamination AGPL | Réécriture propre, attribution, aucune copie de code non permissif |
| Dérive du périmètre (xCloud) | Projet jamais fini | xCloud strictement hors périmètre v1 |
| Pas de matériel de test | Phases P2–P4 bloquées | Mock pour P0–P1, occasion ou bêta-testeurs pour la suite |

## 8. Décisions à prendre avant de coder

- [ ] v1 = **streaming local uniquement** (recommandé) ou xCloud aussi ?
- [ ] Développement sur **branche `xbox`** (zéro risque pour `main`) — OK ?
- [ ] Validation matérielle : achat d'une occasion, prêt, ou uniquement bêta-testeurs ?
- [ ] Lance-t-on **P0 + P1 dès maintenant** (entièrement testables sans console) ?
- [ ] Libellé UI : « Xbox » factuel + mention « non affilié à Microsoft » — OK ?

## 9. Prochaine action suggérée

Démarrer **P0 + P1** sur la branche `xbox` : aucune Xbox n'est nécessaire (abstractions,
`securestore`, mock, auth Microsoft réelle). Dès qu'une console est disponible — achetée,
prêtée ou via bêta-testeurs — enchaîner P2.
