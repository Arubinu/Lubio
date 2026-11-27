# Lubio — Plan complet de l'application de suivi de pilule

> *Lubio* est l'anagramme d'« oubli » : l'app, c'est l'oubli à l'envers. Nom neutre, qui ne révèle pas l'usage de l'app sur l'écran d'accueil.
> Disponibilité à vérifier avant publication : Play Store, F-Droid, GitHub, INPI / EUIPO (classe 9).
> La maquette de référence est `ui.html` (titre de travail « Pulse »).

---

## 1. Vision

Une application **mobile-first, locale par défaut, discrète et fiable** pour ne plus oublier sa pilule (contraceptive en priorité), mais capable de gérer aussi d'autres traitements (vitamines, traitement chronique, médicaments « à la demande »).

Trois promesses :

1. **Ne jamais rater un rappel.** Notifications fiables, relances automatiques, validation directement depuis la notification.
2. **Comprendre en un coup d'œil.** Écran « Focus » du jour, plaquette numérique qui reproduit la vraie plaquette.
3. **Rester privé.** Aucune donnée ne quitte le téléphone sans action explicite. Mode discret, verrouillage, pas de compte obligatoire.

---

## 2. Ce que font déjà les applications existantes

Benchmark des fonctionnalités courantes (myPill, Lady Pill Reminder, Pill Reminder – Kitty, Clue, Flo, MyTherapy, Medisafe, l'app Santé d'iOS avec « Médicaments », etc.) :

| Domaine | Fonctionnalités observées |
|---|---|
| **Rappels** | Heure quotidienne, son personnalisé, rappel répété jusqu'à validation, report (« snooze »), texte de notification personnalisable/discret |
| **Formats de plaquette** | 21/7 (pause), 21+7 placebo, 24/4, 26/2 (pilules multiphasiques), 28 continu (progestatifs), 84/7 (cycle étendu), régimes flexibles |
| **Plaquette visuelle** | Grille reproduisant la plaquette, jour courant mis en évidence, couleurs actives/placebo |
| **Historique** | Calendrier des prises, retards, oublis, statistiques d'observance |
| **Stock / renouvellement** | Nombre de plaquettes restantes, alerte de rachat, rappel de fin d'ordonnance |
| **Oubli** | Conseils en cas d'oubli (souvent génériques), rappel de début de nouvelle plaquette |
| **Cycle** | Suivi des règles, symptômes, humeur (Clue / Flo) |
| **Multi-traitements** | Plusieurs médicaments, horaires multiples, jours spécifiques, « 1 jour sur 2 », prise à la demande (Medisafe, MyTherapy) |
| **Entourage** | Alerter une personne de confiance si une prise n'est pas validée (Medisafe « Medfriend ») |
| **Confidentialité** | Code PIN, nom de l'app/icône discrets, notification neutre |
| **Intégrations** | Widgets, montre (Apple Watch / Wear OS), Apple Santé / Health Connect |
| **Export** | Rapport PDF pour le médecin, sauvegarde/restauration |
| **Divers** | Changement de fuseau horaire, gestion des voyages, mode thème sombre |

**Faiblesses fréquentes constatées** : notifications qui disparaissent sur certains Android (optimisation batterie), validation qui oblige à ouvrir l'app, comptes obligatoires et données envoyées dans le cloud, publicité intrusive, conseils d'oubli trop vagues, mauvaise gestion des fuseaux horaires et du changement d'heure, interface vieillotte.

---

## 3. Nos améliorations (différenciation)

### 3.1 Reprises de la maquette (déjà bien pensées)
- **Écran Focus** avec carte « héros » de la prise en cours, fenêtre de prise (ex. 18h ± 2h).
- **Glisser pour valider** + **validation rapide en 1 tap** + **report +15 min** + **annulation**.
- **Plaquette numérique 2.5D** cliquable pour corriger une prise passée (à l'heure / décalée / oubliée).
- **Mode discret** : les noms de médicaments sont remplacés par des alias (« Routine Soir #01 »).
- **Prise ponctuelle (PRN)** avec délai minimum de sécurité entre deux prises.
- **Stock intelligent** avec alerte J-x.
- **Régularité sur 30 jours** + série sans oubli.
- **Synthèse praticien PDF** anonymisable.

### 3.2 Nouvelles idées
1. **Validation depuis la notification, même app fermée** (bouton « Pris ✓ », « +15 min », « Passer »), qui met à jour l'historique, le stock, le widget et annule les relances. *C'est le cœur du produit.*
2. **Relances en escalade** : rappel → relance à +15 min → +30 min → +1 h, de plus en plus visibles (son, vibration, niveau « time-sensitive » sur iOS). Annulées dès validation.
3. **Aide en cas d'oubli : informative uniquement, jamais prescriptive.** L'app **ne dit jamais quoi faire**. Elle se limite à :
   - des **faits** : « Prise prévue à 18:00, il est 21:40 : 3 h 40 de retard. Jour 14 de la plaquette. » ;
   - un bouton **« Consulter la notice »**, lien saisi par l'utilisateur (ex. base publique des médicaments) ou photo de la notice qu'il a prise lui-même ;
   - un lien vers les **pages officielles d'information** du pays (ex. en France ameli.fr, questionsexualite.fr), dans une liste éditable de liens par pays ;
   - un bouton **« Contacter ma pharmacie / mon médecin »** (numéro enregistré par l'utilisateur) ;
   - un avertissement permanent : « Cette application ne fournit pas d'avis médical. »
   Pas de calcul du type « vous êtes protégée / non protégée », pas de règle 12 h / 3 h codée, pas de « prenez-la maintenant ». C'est ce qui garde l'app **hors du champ des dispositifs médicaux**.
4. **Mode fuseau horaire** : « garder l'heure de mon domicile » (indispensable pour les pilules à fenêtre de 3 h) ou « suivre l'heure locale », avec planificateur de transition progressive en voyage.
5. **Gestion propre du changement d'heure** (été/hiver) : avertissement la veille et choix du comportement.
6. **Planificateur de voyage** : « Je pars du 12 au 26 » → vérifie le stock, rappelle d'emporter la plaquette, propose de décaler les règles (régimes continus, sur avis médical).
7. **Début de plaquette assisté** : rappel la veille de la nouvelle plaquette, rappel de fin de pause.
8. **Alias + icône alternative** : en plus du mode discret, possibilité de changer l'icône/le nom affiché (« Notes », « Routine »).
9. **Verrouillage biométrique** et notifications au contenu masqué sur l'écran verrouillé.
10. **Widgets d'écran d'accueil et d'écran verrouillé** avec bouton de validation (Android Glance, iOS 17 widgets interactifs).
11. **Live Activity (iOS) / notification persistante (Android)** pendant la fenêtre de prise, avec compte à rebours.
12. **Montre** : validation depuis Apple Watch / Wear OS (V2).
13. **Contraceptions non orales** (extension) : patch (3 semaines + 1), anneau (3 + 1), injection (toutes les 12 semaines), implant/DIU (rappel de date de retrait).
14. **Multi-profils sur un même appareil** (parent qui gère le traitement d'un enfant, aidant).
15. **Personne de confiance** (opt-in, V2) : alerte si non validé après X heures, sans révéler le nom du médicament.
16. **Export calendrier (.ics)** et **sauvegarde chiffrée** exportable (fichier) ou synchronisée en chiffrement de bout en bout (V2).
17. **Journal léger** : effets indésirables, saignements, humeur, notes, utile pour la consultation. Sans dériver vers une app de cycle complète.
18. **Zéro pub, zéro tracker tiers**, statistiques d'usage anonymes en opt-in uniquement.
19. **Accessibilité** : alternative au glisser (bouton), grandes polices, lecteurs d'écran, réduction des animations, daltonisme (les états ne reposent jamais que sur la couleur).

---

## 4. Choix technologique

### 4.1 Besoins qui dictent le choix
- Android + iOS **natifs**, web en bonus.
- Notifications **locales planifiées** avec **boutons d'action traités en arrière-plan**.
- UI très personnalisée (plaquette 2.5D, slider, bento cards).
- Widgets / Live Activities → code natif ponctuel inévitable.

### 4.2 Recommandation : **Flutter**

| Critère | Flutter | React Native (Expo + Notifee) | Kotlin/Compose Multiplatform |
|---|---|---|---|
| Android / iOS | ✅ | ✅ | ✅ (iOS encore jeune) |
| Web | ✅ (PWA, correct) | ✅ via react-native-web | ⚠️ expérimental |
| UI sur mesure fidèle à la maquette | ✅ excellent | ✅ | ✅ |
| Actions de notification en arrière-plan | ✅ `flutter_local_notifications` (handler en arrière-plan) | ✅ avec Notifee (Expo seul est limité) | ✅ natif |
| Écosystème / maturité | ✅ | ✅ | ⚠️ |

**Flutter** est retenu : un seul code pour mobile + web, rendu identique partout, bonne gestion des notifications locales, base SQLite solide (Drift). Le code natif (Swift / Kotlin) sera limité aux widgets, Live Activities et montre.

*Alternative crédible* : React Native + Expo (dev build) + Notifee si tu préfères rester en TypeScript/web. La maquette HTML/Tailwind s'y transpose plus directement, mais les notifications demandent plus de travail.

### 4.3 Stack détaillée
- **Langage / UI** : Flutter (Dart 3), Material 3 + composants maison.
- **État** : Riverpod.
- **Navigation** : go_router.
- **Base locale** : Drift (SQLite), chiffrée via SQLCipher (`sqlcipher_flutter_libs`).
- **Notifications** : `flutter_local_notifications` + `timezone` / `flutter_timezone`.
- **Widgets** : `home_widget` + code natif (WidgetKit en Swift, Glance en Kotlin).
- **Biométrie** : `local_auth`.
- **i18n** : `flutter_localizations` + fichiers ARB (`intl`), outil de traduction type Weblate / Crowdin.
- **PDF** : `pdf` + `printing`.
- **Tests** : `flutter_test`, `integration_test`, tests unitaires purs pour le moteur de planification.
- **CI/CD** : GitHub Actions + Fastlane (ou Codemagic) pour les builds iOS/Android, déploiement web statique.

---

## 5. Système de notifications (le point critique)

### 5.1 Comportement fonctionnel
```
18:00  Notification « C'est l'heure 💊 »   [Pris ✓] [+15 min] [Passer]
18:15  Relance 1 (si non validé)
18:30  Relance 2 (niveau plus insistant)
19:00  Relance 3 + lien vers l'assistant d'oubli si la fenêtre se ferme
```
- Appui sur **Pris ✓** → l'app (en arrière-plan, sans s'ouvrir) : enregistre la prise avec l'heure réelle et la source `notification`, décrémente le stock, annule les relances, met à jour le widget, affiche éventuellement une notification de confirmation silencieuse.
- **+15 min** → reprogramme une notification et décale les relances.
- **Passer** → ouvre une confirmation (pour éviter les erreurs) ou enregistre « sauté » selon réglage.
- Contenu **discret** possible : « Rappel de routine » au lieu du nom du médicament.

### 5.2 Contraintes Android
- Permission `POST_NOTIFICATIONS` (Android 13+), demandée au bon moment dans l'onboarding.
- **Alarmes exactes** : `SCHEDULE_EXACT_ALARM` (refusée par défaut sur Android 14+ pour les nouvelles installs → écran explicatif + lien vers le réglage). `USE_EXACT_ALARM` est réservé par Google Play aux apps réveil/calendrier.
- **Redémarrage** : `RECEIVE_BOOT_COMPLETED` pour reprogrammer après reboot ; écouter aussi changement d'heure/fuseau.
- **Optimisation batterie des constructeurs** (Xiaomi, Huawei, Samsung, OnePlus…) : écran guidé « Rendre les rappels fiables » avec instructions par marque (cf. dontkillmyapp.com) et demande d'exclusion d'optimisation.
- Canaux de notification distincts : « Rappels », « Relances », « Stock », « Infos ».
- Le plein écran (`USE_FULL_SCREEN_INTENT`) est restreint sur Android 14 → ne pas en dépendre.

### 5.3 Contraintes iOS
- Limite de **64 notifications locales en attente** → planifier une **fenêtre glissante** (ex. 7 à 10 jours de prises + relances) et la recalculer à chaque ouverture, à chaque validation et via Background App Refresh.
- Actions via `UNNotificationCategory` ; action « Pris » **sans** option `.foreground` pour traitement en arrière-plan ; option `authenticationRequired` si l'utilisateur veut exiger Face ID.
- Niveau d'interruption **Time Sensitive** pour passer les modes Concentration (entitlement standard). Les « Critical Alerts » demandent une autorisation spéciale d'Apple, rarement accordée → ne pas compter dessus.
- Live Activities (iOS 16.1+) pour la fenêtre de prise.

### 5.4 Contraintes Web (PWA)
- Un navigateur **ne peut pas réveiller une page fermée à une heure donnée**. L'API qui le permettait (Notification Triggers) a été abandonnée. Un service worker ne peut pas garder de minuterie une fois l'onglet fermé. *Periodic Background Sync* n'existe que sous Chrome, avec un intervalle minimal d'environ 12 h et une heure imprécise : inutilisable pour des rappels.
- Le seul moyen de recevoir un rappel page fermée est le **Web Push**. Un serveur envoie le message à l'heure prévue via le service de push du navigateur (Google, Mozilla, Apple). **GitHub Pages ne fait que servir des fichiers statiques et ne peut pas envoyer de push.**
- iOS/Safari : Web Push uniquement si la PWA est ajoutée à l'écran d'accueil (iOS 16.4+), **sans boutons d'action**.
- **Décision : la webapp sera 100 % hors ligne, sans serveur, hébergée sur GitHub Pages.**
  - Elle fonctionne hors réseau grâce au service worker et aux données stockées dans le navigateur (IndexedDB).
  - Les rappels ne s'affichent **que si la webapp est ouverte** (onglet ou PWA installée au premier plan / en arrière-plan récent).
  - L'app l'annonce clairement : « Pour des rappels fiables, installez l'app Android / iOS. »
  - Elle sert à consulter et saisir l'historique, à exporter et importer une sauvegarde, et à tester l'app sans l'installer.
- *Option future, hors V1* : un relais push auto-hébergeable (ex. Cloudflare Worker avec cron) pour ceux qui le veulent. Il ne recevrait que des horaires et un identifiant anonyme, jamais de nom de traitement.

### 5.5 Robustesse
- Un **« moteur de planification »** unique (Dart pur, testé) calcule les prochaines prises ; le module notifications ne fait que refléter son résultat.
- **Auto-diagnostic** dans les réglages : « Les notifications sont-elles autorisées ? Alarmes exactes ? Optimisation batterie ? Dernière notification reçue ? » + bouton « Envoyer une notification test ».
- Journal interne des notifications planifiées/délivrées (pour le débogage, local uniquement).

---

## 6. Modèle de données

```
Profile            id, nom, avatar/couleur, verrou, fuseau de référence
Medication         id, profileId, nom, alias_discret, type (pilule_combinée,
                   microprogestatif_LNG, désogestrel, autre_médicament, patch,
                   anneau, injection…), forme, couleur/forme du comprimé,
                   dosage, notes
Regimen            id, medicationId, type (quotidien | tous_les_N_jours |
                   jours_semaine | cyclique | à_la_demande),
                   pattern cyclique (ex. [21 actif, 7 pause] / [24,4 placebo]
                   / [26,2] / [84,7] / continu), heures de prise,
                   fenêtre de tolérance (ex. ±2 h, 3 h, 12 h),
                   mode fuseau (domicile | local), date de début, date de fin,
                   règles PRN (intervalle min, max / 24 h)
Pack               id, regimenId, date de début, nb alvéoles, disposition
                   (lignes/colonnes), couleur par alvéole (multiphasique)
DoseEvent          id, regimenId, packId, prévu_à (UTC + fuseau), statut
                   (en_attente | pris | pris_en_retard | oublié | sauté |
                   pause), pris_à, source (notification | app | widget |
                   montre), note, modifié_le
Stock              medicationId, quantité, seuil d'alerte, date ordonnance,
                   renouvellements restants
JournalEntry       date, type (symptôme, saignement, humeur, note), valeur
Settings           langue, thème, mode discret, biométrie, relances,
                   texte de notification, premier jour de semaine…
```

Principes :
- Les horaires sont stockés en **UTC + identifiant de fuseau** (IANA), jamais en heure locale nue.
- Les `DoseEvent` sont générés à la volée par le moteur et **matérialisés** dès qu'une action est faite → historique fiable, corrections possibles.
- Chaque modification est horodatée (`modifié_le`) pour préparer une synchro future (fusion « dernier écrit gagne » par événement).

---

## 7. Écrans & parcours

### 7.1 Onboarding (≤ 2 min)
1. Bienvenue + promesse de confidentialité (« vos données restent sur votre téléphone »).
2. Langue (pré-sélectionnée selon le système) et thème.
3. « Que voulez-vous suivre ? » → Pilule contraceptive / Autre traitement.
4. Traitement : choix d'un **format générique** (21/7, 21+7 placebo, 24/4, 26/2, 28 continu, 84/7, quotidien, tous les N jours, à la demande…) + nom libre + couleurs. Pas de catalogue de marques en V1 : les noms commerciaux changent d'un pays à l'autre (ex. Optimisette en France, Cerazette ailleurs). Un catalogue communautaire par pays, avec format et couleurs pré-remplis, pourra venir plus tard via des contributions GitHub.
5. Date de début de la plaquette actuelle + position du jour (tap sur l'alvéole d'aujourd'hui).
6. Heure de prise + fenêtre.
7. Autorisations : notifications → alarmes exactes (Android) → optimisation batterie (guidée) → notification test.
8. Options : mode discret, verrouillage biométrique.

### 7.2 Navigation principale (4 onglets)
La maquette a 3 onglets ; on ajoute un onglet **Journal** et on déplace les réglages dans l'en-tête.

| Onglet | Contenu |
|---|---|
| **Focus** (aujourd'hui) | Carte héros (prise en cours / validée), autres prises du jour, PRN, stock, régularité, accès rapide à l'assistant d'oubli si retard |
| **Plaquette** | Plaquette numérique de chaque pilule, navigation entre plaquettes, édition d'une alvéole (bottom sheet), début de nouvelle plaquette |
| **Journal** | Calendrier mensuel des prises, statistiques (observance, retard moyen, séries), notes/symptômes, export PDF/ICS |
| **Traitements** (Protocoles) | Liste des traitements, ajout/modification, stock & ordonnance, archivage |

**Réglages** (icône en haut à droite) : profil(s), langue, thème, notifications & relances, diagnostic de fiabilité, mode discret, icône alternative, verrouillage, fuseau horaire, sauvegarde/restauration, à propos & sources médicales.

### 7.3 Retours sur la maquette
- ✅ À garder : langage visuel bento, slider, carte héros, mode discret, plaquette cliquable, PRN avec sécurité.
- ⚠️ À ajuster :
  - Le slider doit avoir une alternative accessible (bouton « Valider » annoncé par le lecteur d'écran) — le lien « Validation rapide » va dans ce sens, le rendre plus visible.
  - Les états de la plaquette ne doivent pas reposer que sur la couleur (ajouter icône ✓ / ⏱ / ✕).
  - La légende « Lime / Cobalt » parle de couleurs de thème, pas de sens → libellés métiers (« Actif / Placebo / Pause »).
  - Le sélecteur « Cycle 21/7 / Quotidien / 1 jour sur 2 » de l'écran Plaquette est un réglage du traitement, pas une vue → à déplacer dans Traitements.
  - Prévoir l'état « plusieurs prises aujourd'hui » (carte héros = prochaine prise, les autres en liste).
  - Le mode discret doit aussi s'appliquer aux notifications, widgets et exports.
  - Tailwind via CDN et Google Fonts ne seront pas utilisés tels quels : polices embarquées dans l'app (Inter / Space Grotesk, licences OFL ✅).

---

## 8. Multilingue & thèmes

### 8.1 Internationalisation
- **Langues V1** : français, anglais. **V1.x** : espagnol, allemand, italien, portugais. Ensuite selon la demande (arabe/hébreu → prévoir le **RTL** dès le départ : utiliser `start/end` plutôt que `left/right`).
- Fichiers ARB, clés sémantiques (`focus.hero.slideToTake`), pluriels et genres via ICU (`{count, plural, one{…} other{…}}`).
- Dates, heures (12 h / 24 h), premier jour de semaine (L ou D) et initiales des jours **issus de la locale**, jamais codés en dur (la maquette a « L M M J V S D » en dur).
- **Textes des notifications** : rendus par l'OS au moment de la planification → reprogrammer toutes les notifications quand la langue change.
- **Diffusion mondiale** : aucun contenu médical intégré, donc rien à adapter par pays, à part la **liste de liens officiels d'information** (un fichier JSON par pays, enrichi par contributions, avec repli sur des liens internationaux comme l'OMS).
- **Traductions communautaires** : fichiers ARB sur GitHub + Weblate (gratuit pour les projets libres).
- Langue : « Système » par défaut, surcharge possible dans les réglages.

### 8.2 Thèmes
- Choix : **Système (par défaut) / Clair / Sombre**, éventuellement « Sombre AMOLED » (noir pur).
- Design tokens communs, deux palettes :

| Token | Sombre (maquette) | Clair (proposé) |
|---|---|---|
| `bg.app` | `#0D0E11` | `#F6F7F9` |
| `bg.card` | `#16181D` | `#FFFFFF` |
| `border.subtle` | `rgba(255,255,255,.08)` | `rgba(13,14,17,.08)` |
| `text.primary` | `#F4F5F7` | `#0D0E11` |
| `text.secondary` | `#8A909E` | `#5B6170` |
| `accent.primary` (lime) | `#C8F169` | fond `#C8F169`, texte/icône `#4D7300` (contraste AA) |
| `accent.info` (cobalt) | `#4F8BFF` | `#2F6BE0` |
| `accent.warning` (mandarine) | `#FF8A4C` | `#D2601F` |

- Vérifier tous les couples texte/fond en **WCAG AA** (le lime sur blanc ne passe pas en texte → uniquement en fond avec texte foncé).
- Option « couleurs dynamiques » Material You sur Android (V1.x).
- Respect du réglage « réduire les animations » et de la taille de police système.

---

## 9. Confidentialité, sécurité, réglementaire

- **Local-first** : aucune inscription, aucune donnée envoyée par défaut. La contraception est une donnée de santé sensible (RGPD art. 9).
- Base **chiffrée** (SQLCipher, clé dans Keychain / Android Keystore), verrouillage biométrique, masquage dans le sélecteur d'apps (flou de l'écran).
- **Sauvegarde** : export fichier chiffré par mot de passe ; synchro cloud éventuelle uniquement en **chiffrement de bout en bout**. En France, l'hébergement de données de santé pour le compte de tiers relève de la certification **HDS** → à faire vérifier avant toute synchro serveur.
- **Statut dispositif médical** : un outil de rappel et de journal n'est généralement pas un dispositif médical. Une **recommandation personnalisée** (« prenez-la maintenant et utilisez un préservatif 7 jours ») pourrait faire basculer l'app sous le règlement européen **MDR 2017/745**, et sous des règles équivalentes ailleurs (FDA aux USA…). **Règle du projet : aucune directive médicale, ni dans l'app, ni dans les notifications, ni sur le site.** L'app affiche des faits (heures, retard, position dans la plaquette) et renvoie vers la notice, les sources officielles et les professionnels de santé (cf. § 3.2 point 3). À inscrire dans `CONTRIBUTING.md` pour que les contributions la respectent.
- **Diffusion dans tous les pays** : le choix « local-first, sans serveur » règle l'essentiel. Sans données collectées, il n'y a ni RGPD côté hébergement, ni HDS, ni lois américaines sur les données de santé reproductive (ex. *My Health My Data Act* de l'État de Washington) à gérer. Ce choix protège aussi les utilisatrices dans les pays où la contraception est sensible.
- Stores : respecter les règles « applications médicales » (Apple 1.4.1, politique Santé de Google Play, formulaire « Sécurité des données »).
- Mentions légales, politique de confidentialité claire, avertissement « ne remplace pas un avis médical ».
- Pas de SDK publicitaire ; crash reporting (ex. Sentry auto-hébergé ou opt-in) sans données de santé.

---

## 10. Architecture logicielle

```
lib/
  app/                 bootstrap, routes, thème, i18n
  core/
    scheduling/        moteur de planification (Dart pur, 0 dépendance Flutter)
    notifications/     adaptateur flutter_local_notifications, handler arrière-plan
    db/                Drift : tables, DAO, migrations
    security/          biométrie, clé de chiffrement
    l10n/              ARB
  features/
    onboarding/
    focus/
    blister/
    journal/
    treatments/
    settings/
    missed_dose_info/    écran factuel en cas d'oubli (aucune directive)
  shared/              widgets UI (BentoCard, SlideToConfirm, BlisterGrid, PillDot…)
native/
  ios/  Widget (WidgetKit), Live Activity, (V2) watchOS
  android/  Widget (Glance), (V2) Wear OS
data/
  info_links/<pays>.json   liens officiels d'information par pays (contributions)
web/                       manifest PWA, service worker
site/                      site du projet (GitHub Pages)
```

- **Moteur de planification** = cœur testable : entrée (regimen, packs, événements, fuseau, maintenant) → sortie (prochaines prises, état du jour, position dans la plaquette). Couvert par des centaines de tests (DST, fuseaux, années bissextiles, régimes 84/7, PRN…).
- Le **handler de notification en arrière-plan** n'utilise que `core/` (pas d'UI) pour écrire en base, reprogrammer et rafraîchir le widget.
- Widgets natifs lisent un **état partagé minimal** (App Group iOS / SharedPreferences Android) écrit par l'app : prochaine prise, statut, alias si mode discret.

---

## 11. Feuille de route

### Phase 0 — Cadrage (1–2 sem.)
- Valider périmètre V1, nom, identité, pays de lancement.
- Maquettes Figma clair + sombre à partir de `ui.html`, parcours onboarding et assistant d'oubli.
- Prototype technique : **notification avec bouton « Pris » traité app fermée** sur Android (plusieurs marques) et iOS. *Valider ce risque avant tout le reste.*

### Phase 1 — MVP (6–10 sem.)
- Onboarding, 1 pilule contraceptive (tous formats courants), plaquette numérique.
- Écran Focus, validation (slider, tap, notification), report, annulation.
- Relances en escalade, diagnostic de fiabilité, notification test.
- Historique simple + édition d'une alvéole.
- Stock + alerte de rachat.
- FR + EN, thème système/clair/sombre.
- Mode discret, verrouillage biométrique, base chiffrée.
- Export/import de sauvegarde chiffrée.
- Bêta Android (APK sur GitHub Releases / test interne Play) + webapp sur GitHub Pages.

### Phase 2 — V1.0 publique (4–6 sem.)
- Multi-traitements (quotidien, tous les N jours, jours précis, PRN avec sécurité).
- Journal (symptômes, notes) + statistiques + export PDF praticien.
- Écran d'aide en cas d'oubli (faits + notice + liens officiels + contact pharmacie).
- Widget Android avec bouton de validation.
- Mode fuseau horaire + gestion du changement d'heure.
- Icône alternative.
- Publication stores.

### Phase 3 — V1.x
- **Version iOS** (App Store, widgets iOS, Live Activity).
- Notification persistante Android, planificateur de voyage.
- Contraceptions non orales (patch, anneau, injection, rappels implant/DIU).
- Nouvelles langues + RTL, Material You.
- Webapp PWA hors ligne sur GitHub Pages (même code Flutter), site du projet.
- Intégration Apple Santé / Health Connect (opt-in).

### Phase 4 — V2
- Montres (watchOS, Wear OS).
- Multi-profils, personne de confiance.
- Synchro multi-appareils chiffrée de bout en bout.

---

## 12. Qualité & tests

- **Tests unitaires** du moteur : formats de plaquettes, DST (dernier dimanche de mars/octobre), voyages Paris → Tokyo/New York, plaquette commencée en milieu de semaine, oublis multiples, PRN.
- **Tests d'intégration** : flux onboarding → première notification → validation depuis la notification.
- **Matrice d'appareils réels** : Pixel, Samsung, Xiaomi, OnePlus/Oppo, Huawei (si possible), iPhone récent + ancien iOS supporté. Scénarios : app tuée, téléphone redémarré, mode économie d'énergie, Ne pas déranger / Concentration.
- **Accessibilité** : TalkBack / VoiceOver, police 200 %, contrastes.
- **Bêta testeurs** ciblés (utilisatrices de pilules à fenêtre courte, voyageurs).

---

## 13. Modèle : open source & gratuit

- **Code sur GitHub**, entièrement gratuit, sans pub ni tracker.
- **Licence : GPL-3.0-or-later.** Toute version modifiée et redistribuée doit publier son code sous la même licence, donc rester vérifiable (pas de copie fermée avec pubs ou traqueurs). Chaque fichier source portera l'en-tête SPDX `GPL-3.0-or-later`. Toutes les dépendances doivent avoir une licence compatible (MIT, BSD, Apache-2.0, LGPL), à vérifier en CI.
- **GitHub Pages** :
  - le site du projet (présentation, captures, FAQ, confidentialité) ;
  - la **webapp PWA** elle-même, par exemple sous `/app`, construite et déployée par GitHub Actions.
- **Distribution** :
  - **Android** : GitHub Releases (APK signé) + **F-Droid** (idéal pour un projet libre ; impose de n'utiliser aucune dépendance propriétaire, donc pas de Firebase, ce qui tombe bien) + Google Play (25 $ une fois, optionnel).
  - **iOS** : App Store obligatoire en pratique (compte développeur **99 $/an**). Les boutiques alternatives ne concernent que l'UE. Sans compte, pas de distribution iOS : à décider.
- **Dons** facultatifs (GitHub Sponsors, Liberapay) pour couvrir le compte Apple.
- Fichiers de base du dépôt : `README`, `LICENSE`, `CONTRIBUTING.md` (avec la règle « aucune directive médicale »), `SECURITY.md`, `PRIVACY.md`, modèles d'issues, CI qui vérifie le format des traductions.

---

## 14. Questions ouvertes

Décidé :
- ✅ Tous les traitements dès la V1 (pilule contraceptive + médicaments, vitamines, ponctuels).
- ✅ Diffusion dans tous les pays, à commencer par le français et l'anglais.
- ✅ Aucune directive médicale : informations factuelles et renvois uniquement.
- ✅ Webapp hors ligne sans serveur, sur GitHub Pages ; rappels fiables sur mobile natif.
- ✅ Open source, gratuit, sur GitHub.
- ✅ Flutter.
- ✅ Android + web d'abord. iOS plus tard : le code Flutter reste compatible, seul le code natif iOS (widgets, Live Activity) est reporté.

- ✅ Nom : **Lubio** (anagramme d'« oubli » ; disponibilité à vérifier).
- ✅ Licence : **GPL-3.0-or-later**.

Prochaine étape : phase 0, avec la création du projet Flutter et le prototype de notification « Pris ✓ » qui fonctionne app fermée sur Android.
