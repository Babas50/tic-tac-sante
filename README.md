# Tic-Tac Santé

Application Android simple et sobre qui rappelle l'heure des médicaments. Elle fonctionne **sans internet, sans compte et sans serveur** : tout reste sur le téléphone. Internet ne sert qu'au bouton **Mise à jour**, quand vous l'utilisez, et aucune donnée n'est envoyée.

- Rappels **tous les jours**, **1 jour sur 2**, **1 jour sur 3**, **tous les N jours**, **certains jours de la semaine** ou **une seule fois**, à une ou plusieurs heures (y compris en modifiant un rappel existant : touchez une heure pour la changer, chaque heure ajoutée devient un rappel de plus), avec la quantité de votre choix (½ comprimé, 2 gouttes...).
- **Durée du traitement** : sans date de fin, ou **pendant N jours** (raccourcis 5, 7, 10, 14, 30 jours, ou choix du dernier jour). Si le traitement **a déjà commencé**, indiquez son premier jour : la durée se compte depuis ce jour-là (« Aujourd'hui : jour 4 sur 10 »), sans compter d'oubli avant la création du rappel. Le rappel s'arrête tout seul après le dernier jour, la notification du dernier jour le signale, et la liste des rappels affiche « Jusqu'au ... inclus » puis « Terminé le ... ».
- **Quantité par endroit** pour les gouttes, pulvérisations, doses et applications : **chaque narine**, **chaque œil**, **chaque oreille**, ou un seul côté (« 2 pulvérisations dans chaque narine », « 1 goutte dans l'œil gauche »). L'endroit apparaît partout : notification, Aujourd'hui, Historique et PDF.
- Notification avec trois boutons : **Pris**, **Dans 30 min**, **Dans 1 h**. Dans l'application, on peut aussi reporter de 15 min ou 2 h.
- **Relance automatique** 15 minutes plus tard si personne n'a répondu.
- Alarmes à l'heure exacte, même téléphone en veille, et **reprogrammées après un redémarrage**.
- **Mes médicaments** : une ligne courte par médicament (nom et heures des rappels), avec une **recherche** qui ignore accents et majuscules (« levo » trouve Lévothyrox). Le descriptif, les consignes et les rappels sont dans la fiche du médicament.
- **Importer une liste** de médicaments préparée sur ordinateur (Excel ou CSV), à partir d'un modèle fourni par l'appli, avec vérification avant import.
- **Écran Aujourd'hui** : un « pilulier » montre d'un coup d'œil les prises de la journée (une case par prise). Une prise validée devient une ligne compacte, sans bouton : impossible de l'annuler par erreur.
- **Prise en plus** (bouton jaune en bas à droite de l'écran Aujourd'hui, distinct du « J'ai pris » des rappels ; **déplaçable** : gardez le doigt appuyé dessus une demi-seconde puis faites-le glisser, il se range contre le bord le plus proche et garde sa place ; **Réglages > Réinitialiser la position** le remet en bas à droite) : une prise en plus, hors rappel (par exemple contre une douleur). Ces prises ponctuelles s'affichent sur fond jaune avec l'étiquette « PONCTUELLE », sur Aujourd'hui comme dans l'Historique. L'appli rappelle l'heure de la dernière prise du jour et la consigne du médicament (« espacer de 6 heures »...).
- **Corriger en deux gestes** : touchez une prise (sur Aujourd'hui ou dans l'Historique) pour ouvrir son détail, puis « Corriger l'heure ou la quantité », « Je ne l'ai pas pris » ou, pour un oubli, « En fait, je l'ai pris ».
- **Historique** : pris, prise en plus, oublié (un report n'y figure, comme dans le rapport PDF, que si la prise a finalement été oubliée ; une prise reportée puis confirmée apparaît simplement comme prise), avec heure prévue et heure réelle, taux de prises respectées sur 7 jours, 30 jours ou depuis le début.
- **Export pour le médecin** : « Créer le PDF » enregistre un document d'une à deux pages (nom, date de naissance, traitement en cours, taux de prises respectées) dans **Téléchargements**. Ensuite : **envoyer au médecin par e-mail** (PDF déjà joint), partager autrement, ouvrir ou imprimer. Les documents déjà créés restent listés.
- **Sauvegarde / restauration** de toutes les données dans un fichier.
- Pensée pour les seniors : gros boutons (56 px), gros textes qui suivent la taille de police d'Android sans jamais être coupés, fort contraste, police **Atkinson Hyperlegible** (conçue pour les personnes malvoyantes, intégrée à l'appli), une seule couleur principale et un code couleur constant pour les statuts : vert = pris, jaune = prise ponctuelle, ambre = reporté, rouge = oublié, toujours accompagné d'une icône et d'un texte.

## Installer l'application sur le téléphone

1. Sur le téléphone Android, ouvrez cette page :
   **https://github.com/Babas50/tic-tac-sante/releases/latest**
2. Dans la partie **Assets**, touchez **tic-tac-sante.apk**. Le téléchargement démarre.
3. Ouvrez le fichier téléchargé (notification « Téléchargement terminé » ou application **Fichiers** > **Téléchargements**).
4. Android affiche « Pour votre sécurité, l'installation d'applications inconnues est bloquée » :
   - touchez **Paramètres** ;
   - activez **Autoriser cette source** (pour Chrome ou pour l'application Fichiers) ;
   - revenez en arrière et touchez **Installer**.
5. Si Google Play Protect affiche un avertissement (« application non vérifiée »), touchez **Plus de détails** puis **Installer quand même**. C'est normal : l'application ne passe pas par le Play Store.
6. Ouvrez **Tic-Tac Santé** et suivez les 3 étapes du premier lancement.

> Après l'installation, vous pouvez désactiver « Autoriser cette source » dans les paramètres : cela ne supprime pas l'application.

### Le premier lancement

L'application demande trois autorisations. Touchez chaque bouton **Autoriser** et acceptez :

1. **Notifications** : pour afficher les rappels.
2. **Alarmes exactes** : pour sonner à la minute près (souvent déjà accordée).
3. **Batterie / ne pas optimiser** : pour qu'Android ne bloque pas les rappels.

Sur certains téléphones (Xiaomi, Huawei, Oppo, OnePlus, certains Samsung), il faut aussi aller dans **Paramètres > Applications > Tic-Tac Santé > Batterie** et choisir **Sans restriction**, et activer le **démarrage automatique** s'il existe. Le site https://dontkillmyapp.com donne la marche à suivre par marque.

Pour vérifier : **Réglages > Tester une notification**, puis verrouillez le téléphone et attendez une minute.

### Envoyer le PDF à votre médecin par e-mail

Dans **Réglages > Mon profil**, renseignez le nom et l'e-mail de votre médecin (facultatif). Après **Export pour le médecin > Créer le PDF**, le bouton **Envoyer au Dr ...** ouvre votre messagerie avec le destinataire, l'objet et le PDF déjà remplis : il ne reste qu'à appuyer sur Envoyer. Sans e-mail enregistré, la messagerie s'ouvre avec le PDF joint et vous choisissez le destinataire.

Sur Android 9 ou plus ancien, le PDF reste dans l'application (pas de copie dans Téléchargements) et l'envoi passe par le menu de partage.

### Importer une liste de médicaments

1. **Médicaments > Importer**, puis **M'envoyer par e-mail** (ou **Télécharger le modèle**) pour récupérer le fichier `modele-tic-tac-sante.xlsx`.
2. Sur un ordinateur, ouvrez-le avec Excel, LibreOffice ou Google Sheets et remplissez l'onglet **Mes médicaments**, une ligne par médicament. L'onglet **Mode d'emploi** explique chaque colonne :

| Colonne | Obligatoire | Exemple |
|---|---|---|
| Médicament | oui | Doliprane 1000 mg |
| Description | non | Paracétamol, douleur |
| Consigne | non | 3 maximum par jour |
| Heures de prise | non (vide = pas de rappel) | 08:00 ; 20:00 |
| Quantité | non (vide = 1) | 1,5 |
| Unité | non (vide = comprimé) | goutte |
| Fréquence | non (vide = tous les jours) | 1 jour sur 2, ou Lundi, Jeudi |

   Liste dans Word : copiez le tableau et collez-le dans le modèle en case A2 (l'appli ne lit pas les fichiers Word directement). Les lignes d'exemple laissées telles quelles sont ignorées.
3. Renvoyez le fichier sur le téléphone (e-mail, Drive...), puis **Choisir le fichier**. L'écran **Vérifier avant d'importer** montre ce qui sera ajouté, les lignes ignorées ou à compléter, et les médicaments déjà présents (**Garder** ou **Remplacer**). Rien n'est enregistré avant **Importer**, et une sauvegarde de sécurité est faite juste avant.

### Mettre à jour

Depuis l'application : **Réglages > Mise à jour > Rechercher une mise à jour**. Si une nouvelle version est publiée, touchez **Télécharger et installer**, puis **Installer** sur l'écran d'Android. Les données sont conservées.

- La première fois, Android demande d'autoriser Tic-Tac Santé à installer des applications : activez **Autoriser cette source** puis revenez en arrière, l'installation reprend.
- L'application compare son numéro de build à celui de la dernière Release GitHub. Elle n'installe que les APK signés avec la même clé (ceux des Releases) ; un APK d'essai de PR ne peut pas remplacer la version installée.
- Le dépôt doit rester **public** : l'application lit la Release sans compte ni jeton.

Sans le bouton (versions plus anciennes) : téléchargez le nouvel APK depuis la même page et installez-le par-dessus. Par précaution, faites d'abord **Réglages > Sauvegarder mes données**.

## Changer de téléphone

1. Sur l'ancien téléphone : **Réglages > Sauvegarder mes données**, puis envoyez le fichier par e-mail ou enregistrez-le sur Drive.
2. Sur le nouveau : installez l'application, puis **Réglages > Restaurer une sauvegarde** et choisissez le fichier.

## Pour les développeurs

Application Flutter (Android uniquement).

```bash
flutter pub get
flutter test                    # logique, PDF, et aucun texte coupé jusqu'à une police x2
flutter test test/screens --run-skipped --update-goldens   # captures dans build/screens/
flutter build apk --release
```

À chaque envoi sur la branche `main`, GitHub Actions (`.github/workflows/build-apk.yml`) lance l'analyse et les tests, compile l'APK et publie une Release avec le fichier `tic-tac-sante.apk`.

Organisation du code :

- `lib/core/` : modèles, logique (occurrences, oublis, statistiques), stockage local, notifications, PDF, documents exportés (`documents.dart`), import Excel/CSV (`med_import.dart`, lecture .xlsx sans dépendance lourde via `archive` et `xml`).
- `lib/ui/` : écrans (Aujourd'hui, Médicaments, Historique, Réglages, Nouveau rappel, Export...). `theme.dart` regroupe les couleurs et la police, `widgets.dart` les composants communs (lignes de prise, pastilles de statut, choix segmentés), `intake_sheet.dart` le panneau de détail d'une prise, `import_screen.dart` l'import d'une liste.
- `android/.../MainActivity.kt` : canal `fr.babas50.tictac/documents` (copie du PDF ou du modèle Excel dans Téléchargements via MediaStore, ouverture, envoi par e-mail avec pièce jointe).
- `assets/import/modele-tic-tac-sante.xlsx` : modèle d'import, généré par `python3 tool/make_import_template.py` (openpyxl). Ses lignes d'exemple doivent rester identiques à `templateExamples` dans `med_import.dart`.
- `assets/fonts/` : police Atkinson Hyperlegible (Braille Institute, licence SIL OFL 1.1, voir `OFL.txt`).
- `test/` : tests unitaires et tests d'affichage en grande police.

Fonctionnement des rappels : chaque prise est programmée comme une alarme exacte (`exactAllowWhileIdle`) avec sa relance, sur une fenêtre glissante de 3 à 14 jours qui est prolongée à chaque ouverture de l'application et à chaque bouton touché dans une notification. Le récepteur `BOOT_COMPLETED` reprogramme les alarmes après un redémarrage.

**Signature** : la clé de signature n'est pas dans le dépôt. Elle est fournie au workflow par quatre secrets GitHub Actions (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`, dans *Settings > Secrets and variables > Actions*). Gardez une copie privée du fichier de clé : sans elle, les mises à jour ne pourront plus s'installer par-dessus l'application. Une compilation locale sans ces variables utilise la clé de debug.
