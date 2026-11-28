# TODO

Chaque point garde la demande d'origine, suivie de ce qui a été fait.
Vérifié par l'analyse, les tests (51) et des captures, mais **pas encore sur un vrai téléphone**.

- [x] **Le champ du code pour l'import force la majuscule.**
  C'est une bonne idée sauf si c'est un code non généré par l'application.
  > Fait : plus de majuscules forcées. Le code s'affiche comme il est tapé, et le champ précise que les espaces, tirets et majuscules ne comptent pas. C'était déjà vrai au chiffrement, y compris pour un code choisi soi-même : il donnera toujours le même résultat.

- [x] **Icône d'application en rapport avec elle, et icône/nom modifiables pour rester discret.**
  Est-ce qu'il faudrait aussi proposer de configurer ça lors du premier lancement ?
  > Fait : nouvelle icône Lubio, un comprimé sécable avec une pastille « pris ✓ ». Elle existe en version adaptative et monochrome (icônes à thème d'Android 13+), et sert aussi pour la webapp et le favicon.
  > Réglages → Confidentialité → **Icône de l'application** : Lubio, Agenda, Notes, Météo ou Calculatrice. Le nom affiché change avec l'icône.
  > Le choix est aussi proposé au premier lancement, à l'étape Apparence.
  > Une fois l'app déguisée, ou en mode discret, les notifications prennent une icône de cloche neutre.
  > Limites d'Android : le nom « Lubio » reste visible dans les réglages d'Android et dans l'en-tête des notifications. Certains écrans d'accueil retirent le raccourci au changement : il faut alors le remettre depuis la liste des applications. L'app l'indique.

- [x] **Import au premier lancement : on ne passe pas par le panneau d'autorisations.**
  > Fait : après un import, si les rappels sont activés mais qu'Android bloque encore quelque chose, la liste des autorisations s'affiche, comme à la fin du premier tour. Si tout est déjà autorisé, rien ne s'affiche.

- [x] **Export : bouton grisé tant que la case n'est pas cochée.**
  > Fait : le bouton désactivé est maintenant gris, avec un texte atténué. Ça vaut pour tous les boutons principaux de l'app.

- [x] **Expliquer à quoi sert l'export et à quoi sert l'import.**
  > Fait : chacun est présenté avec un schéma de son sens (téléphone → fichier, ou fichier → téléphone) et une phrase d'usage. Par exemple : « à faire avant de changer de téléphone », ou « remplace les données actuelles ». Le même schéma est rappelé en haut des deux écrans.

- [x] **Charger les données d'exemple : aucune mise en garde.**
  > Fait : s'il y a des données, une confirmation est demandée, avec trois choix : Annuler, **Sauvegarder d'abord** (ouvre l'export) ou Remplacer.

- [x] **Champ « Nom » vidé puis retour : remettre la valeur par défaut.**
  > Fait : au premier tour, un nom laissé vide redevient le nom par défaut dès qu'on change d'étape.

- [x] **Les 28 jours : corrigés pour la plaquette, mais pas à la création du traitement. Où entrer le nombre de comprimés par boîte ?**
  > Fait :
  > - **Nouveau protocole** : champ « Comprimés par boîte ».
  > - **Premier tour** : « Comprimés par boîte » (une boîte peut contenir plusieurs plaquettes) et, en prise continue, « Comprimés par plaquette ».
  > - **Après coup** : Protocole → Stock et ordonnance → **Comprimés par boîte** (il faut l'APK d'aujourd'hui).
  > - La plaquette affichée suit la taille de la plaquette, ou de la boîte, et le nombre de prises par jour.

- [x] **Traitements prescrits en quantité ou en grammage différents, y compris en cours de traitement, sans changer les prises déjà enregistrées (ni le PDF).**
  > Fait :
  > - Chaque traitement a une **dose** : une quantité par prise, par quart de comprimé (¼, ½, 1, 1½…), et un dosage facultatif (« 20 µg »).
  > - Protocole → **Dose** : on la change **à partir d'une date** choisie, aujourd'hui par défaut. L'historique des changements s'affiche dessous.
  > - Chaque prise enregistrée **garde la quantité et le dosage du moment**. Le stock, l'historique et la synthèse PDF ne changent donc jamais après coup.
  > - Le PDF ajoute une colonne Dose et la liste des changements.
  > - Le stock tient compte des demi-comprimés.
  > - La notification indique la dose quand ce n'est pas « 1 comprimé ».
  > - Lubio n'enregistre que ce qui est saisi, sans jamais proposer de dose.

- [x] **Proposer l'ouverture du PDF une fois l'export validé ?**
  > Fait (Android) : la confirmation « Synthèse enregistrée » a un bouton **Ouvrir**.

- [x] **Couleur de pilule : impossible de la changer, et pas de couleur personnalisée.**
  > Fait : la couleur se change dans Protocole (fiche du traitement). En plus des quatre couleurs proposées, une **couleur personnalisée** se choisit avec trois curseurs : teinte, intensité, luminosité.

- [x] **Médicaments à prendre plusieurs fois par jour ?**
  > Fait : jusqu'à **6 heures de prise par jour**. On en ajoute avec « + Heure », on les modifie d'un appui et on les retire avec ×.
  > - Chaque prise a son rappel, ses relances et son bouton « Pris ✓ ».
  > - Focus affiche la prochaine prise (« Prise 2/3 »).
  > - Plaquette : un jour n'est « pris » que si toutes ses prises le sont. Sinon la case affiche « 1/2 », et un appui permet de choisir la prise à corriger.
  > - Régularité et PDF : une ligne par prise.

- [x] **Légende « Plaquette » avec une pilule bleue : « Pris » et « Sans prise » de la même couleur.**
  > Fait : la légende n'utilise plus de couleur qu'une pilule peut avoir.
  > - **Pris** : la pilule, dans sa couleur.
  > - **Hors fenêtre** : la pilule entourée d'un anneau orange.
  > - **Pause** : un point gris neutre.
  > - **Sans prise** : un tiret.

## Aussi fait

- [x] **Publication en APK** pour les stores alternatifs, puisque pas de Play Store pour le moment.
  > Un tag `vX.Y.Z` crée une release GitHub en brouillon, avec les fichiers suivants :
  > - un APK par processeur, plus un APK universel, signés avec ta clé et vérifiés avant publication ;
  > - l'AAB, gardé pour plus tard ;
  > - les symboles de débogage et les sommes SHA-256.
  >
  > Les APK n'embarquent pas les métadonnées signées par Google, que les stores alternatifs refusent ou signalent. Voir le README, section Publication.

## Nouvelles demandes

- [x] **Fiche pour les stores alternatifs** : description, captures et notes de version au format `fastlane/metadata` (F-Droid, IzzyOnDroid).
  *Fait :* français et anglais, 7 captures, icône et bannière, régénérables avec `tool/store_listing.py`.
- [x] **Build reproductible** pour F-Droid : leur APK identique au nôtre, donc même signature.
  *Fait :* 0 différence entre deux builds propres dans le même dossier ; recette brouillon dans `fdroid/fr.pergens.lubio.yml`.
- [x] **Voyage / fuseau horaire** : choisir si le rappel suit l'heure locale ou garde la même heure absolue (sans rien recommander).
  *Fait :* Réglages › Voyage et fuseau horaire.
- [x] **Prévenir avant la plaquette suivante** (option), utile aussi pour remplir un pilulier.
- [x] **Suspendre les rappels sur une période**, sans compter ces jours comme oubliés.
- [x] **Modifier ou supprimer une prise « à la demande »**.
- [x] **Export CSV** de l'historique.
- [x] **Passe d'accessibilité** : TalkBack, très grandes polices, contrastes.
  *Fait :* zones de toucher de 48 dp, libellés, police ×2 sans débordement, contrastes ≥ 4,5 (tests automatiques).
- [x] **Langues** : langues européennes et langues les plus parlées dans le monde.
  *Fait :* 38 langues, dont l'arabe, le persan et l'ourdou (de droite à gauche). Traductions automatiques, à faire relire. Le PDF reste en anglais pour l'arabe, le persan, l'ourdou, le hindi, le bengali, le chinois, le japonais et le coréen (sa police n'a pas ces écritures).
- [x] **Tuile « Pris ✓ »** dans les réglages rapides d'Android.
  *Fait :* confirme la prochaine prise du jour (la plus tôt prévue, tous traitements confondus) et l'annonce par une courte notification. Icône neutre si l'app est déguisée ou en mode discret. Réglages › Rappels › « Ajouter la tuile » (Android 13+, sinon à la main).
- [x] **Widget d'écran d'accueil** : prochaine prise, bouton « Pris ✓ » et stock.
  *Fait :* se met à jour dès qu'une prise est enregistrée, app ouverte ou non, et passe au jour suivant tout seul. Alias en mode discret. Réglages › Rappels › « Ajouter le widget » (Android 8+, sinon à la main).
- [x] **Montre connectée** : rien à ajouter. Android transmet déjà les rappels et leurs boutons « Pris ✓ » et « +15 min » à la montre.
- [x] **Prise non confirmée la veille** : une question le lendemain, sans aucun conseil.
  *Fait :* notification à 9 h (boutons « Pris ✓ » et « Non pris » s'il n'y a qu'une prise en question) et bandeau dans Focus. « Pris » enregistre l'heure prévue, comme « Marquer pris à l'heure » ; l'heure réelle peut être choisie depuis le bandeau. Réglages › Rappels, activé par défaut, jamais pour les jours d'avant l'installation de cette version.
- [x] **Plusieurs personnes**, très simple, invisible avec une seule.
  *Fait :* Réglages › Personnes suivies › « Ajouter une personne » (juste un prénom). Dès deux personnes, leurs prénoms s'affichent en haut des onglets : un appui pour passer de l'une à l'autre. Chacune a ses traitements, sa plaquette, son journal et sa synthèse PDF (avec son prénom). Les rappels de tout le monde restent actifs et commencent par le prénom (« Léa · Vitamine D »). Verrouillage, mode discret et réglages communs. Supprimer une personne efface ses données ; la sauvegarde contient tout le monde.

- [x] **Exporter une seule personne.**
  *Fait :* avec plusieurs personnes, l'écran de sauvegarde propose « Tout le monde » ou un prénom. Une personne seule est exportée comme les données d'une personne unique : importée sur son téléphone, elle remplace ce qu'il contient.
- [x] **Revue de sécurité** (voir le message de revue) :
  - sauvegarde : nombre d'itérations borné à l'import (fichier piégé), contenu mal formé refusé proprement ;
  - code de l'app : les essais ratés et la pause comptent même si l'app est fermée, pause qui double jusqu'à 15 min ;
  - tuile depuis l'écran verrouillé : déverrouillage demandé d'abord ; bouton du widget ignoré sur un écran verrouillé ;
  - widget : ses données ne sont gardées que s'il est posé, et il montre l'alias quand l'app est verrouillée ;
  - notification de confirmation masquée sur l'écran de verrouillage, comme les autres ;
  - export CSV : un texte qui commence comme une formule reste du texte dans le tableur ;
  - code de sauvegarde copié : marqué sensible (Android 13+) ;
  - version web : moteur de rendu servi avec l'app, plus depuis le CDN de Google ;
  - actions GitHub fixées par leur commit, mises à jour par Dependabot, et attestation de provenance signée pour chaque fichier publié.

- [x] **Polices compactes** pour les écritures non latines.
  *Fait :* polices Noto réduites par `tool/make_fonts.py` à ce que Lubio affiche (1,3 Mo en tout). Aucun texte de l'app ne dépend plus des polices du système ni, sur le web, de Google. Un test échoue si une traduction ajoute un caractère non couvert.
- [x] **Protection des données sur le web**, au choix (Réglages › Confidentialité) :
  - *Ce navigateur* (par défaut) : clé non exportable, ni lisible ni copiable ;
  - *Clé d'accès (passkey)* : empreinte, visage ou code de l'appareil à chaque ouverture ;
  - *Phrase secrète* : demandée à chaque ouverture (12 caractères minimum).
  Changer de choix rechiffre tout avec une nouvelle clé. Les anciennes données passent automatiquement à la nouvelle clé.
- [x] **Webapp installable et hors ligne.**
  *Fait :* service worker de Lubio (celui de Flutter ne fait plus que se désinscrire) ; il garde les fichiers au premier passage, seulement le moteur de rendu utilisé par ce navigateur (environ 17 Mo). Les données sont protégées de l'effacement automatique quand le navigateur l'accepte. Aide à l'installation sur la page de présentation.
- [x] **Deuxième revue de sécurité (web).**
  - changement de clé en deux temps : tout est rechiffré avant de basculer, une page fermée au milieu ne perd plus rien ;
  - anciennes clés effacées d'IndexedDB après un changement ;
  - phrase secrète : facteur de travail falsifié refusé ;
  - politique de sécurité du contenu : seuls les fichiers de Lubio s'exécutent, les données ne peuvent partir que vers le site (et Google Fonts pour un caractère rare) ;
  - page jamais affichée dans le cadre d'un autre site ;
  - pas de « Referer » envoyé.

## Reste à faire

- [ ] Tester sur un vrai téléphone, notamment :
  - le changement d'icône ;
  - plusieurs prises par jour avec les notifications ;
  - « Ouvrir » sur le PDF ;
  - « Pris ✓ » app fermée ;
  - la tuile des réglages rapides ;
  - le widget (bouton « Pris ✓ », passage à minuit, mise à jour après un « Pris ✓ » depuis une notification) ;
  - la question du lendemain à 9 h ;
  - deux personnes avec des rappels à la même heure.
- [ ] Créer la clé de signature, puis renseigner les secrets GitHub (voir le README).
- [ ] Version web, à tester dans de vrais navigateurs (Chrome, Firefox, Safari, Edge ; ordinateur et téléphone) :
  - mise à jour depuis l'ancienne version : les données doivent passer à la nouvelle clé sans perte ;
  - clé d'accès (passkey) : création, déverrouillage à la réouverture, refus, puis « Accès perdu ? » ;
  - phrase secrète : changement, déverrouillage, mauvaise phrase.
  - installation (« Ajouter à l'écran d'accueil »), ouverture hors ligne, passage à une nouvelle version ;
  - Safari (iPhone) : l'app installée a des données séparées de Safari.
  (Déjà vérifié dans Edge sans interface : clé non exportable, verrouillage par phrase, changement de clé interrompu sans perte, chargement sans aucune requête vers Google, installable sans erreur, ouverture avec le serveur coupé. Le Chrome portable échoue dans son propre stockage de cache, avant tout fichier de Lubio : à revérifier dans un Chrome installé.)
- [x] Choisir l'identifiant définitif de l'app **avant la première version publique** : `fr.pergens.lubio` (domaine pergens.fr). Il ne pourra plus changer ensuite.
