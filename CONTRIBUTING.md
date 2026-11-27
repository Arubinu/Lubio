# Contribuer à Lubio

Merci de votre intérêt ! Quelques règles s'appliquent à toutes les contributions (code, traductions, textes, site).

## 1. Aucune directive médicale (règle absolue)

Lubio est un outil de **rappel et de journal**, pas un dispositif médical. Ni l'application, ni les notifications, ni le site ne doivent :

- dire à l'utilisateur quoi faire (« prenez-la maintenant », « utilisez un préservatif pendant 7 jours »…) ;
- évaluer une protection ou un risque (« vous êtes protégée », « risque de grossesse ») ;
- coder une règle médicale (fenêtres de 3 h / 12 h, conduite à tenir après un oubli…).

Ce qui est permis :

- des **faits** : heure prévue, heure réelle, retard, position dans la plaquette ;
- des **renvois** : notice du médicament, liens vers des sites officiels d'information, contact du pharmacien ou du médecin ;
- l'avertissement « Lubio ne fournit pas d'avis médical ».

Une contribution qui enfreint cette règle sera refusée, même si son contenu est médicalement exact.

## 2. Vie privée

- Aucune donnée ne quitte l'appareil sans action explicite de l'utilisateur.
- Aucun SDK publicitaire, de suivi ou d'analytics tiers.
- Aucune dépendance propriétaire (Firebase, Google Play Services…) : l'app doit pouvoir être publiée sur F-Droid.

## 3. Licence

- Le projet est sous **GPL-3.0-or-later**. En contribuant, vous acceptez que votre contribution soit publiée sous cette licence.
- Chaque nouveau fichier source commence par `// SPDX-License-Identifier: GPL-3.0-or-later`.
- Les dépendances ajoutées doivent avoir une licence compatible : MIT, BSD, Apache-2.0, LGPL, MPL-2.0 ou GPL.

## 4. Code

- Les commandes Flutter passent par `./tool/flutter.sh` (ou `.\tool\flutter.ps1`), voir le [README](README.md).
- Avant une pull request : `./tool/flutter.sh analyze` et `./tool/flutter.sh test` passent sans erreur.
- Toute logique de planification (horaires, cycles, fuseaux, changement d'heure) doit être couverte par des tests unitaires.
- Les textes affichés passeront par les fichiers de traduction (ARB) dès que l'internationalisation sera en place ; ne pas coder de texte en dur dans les nouveaux écrans.

## 5. Traductions

Les traductions sont bienvenues. Les termes doivent rester neutres et informatifs (voir la règle 1).
