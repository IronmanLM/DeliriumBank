## Version 2.1.5 : bordereaux et catalogues de guilde

Commandes de craft et besoins en composants, catalogues par métier avec recherche et filtre, artisans regroupés, composants présents dans chaque métier qui les utilise, signalement des besoins en infobulle et correctif de déplacement en combat. Voir [les notes de version](CHANGELOG.md).

# Delirium Bank — WoW Forever

Sacs compacts, banques de Délirium, bordereaux de commande, courrier privé et tissus possibles des ennemis.

## Installation avec WowUp

Après publication d’une version GitHub :

1. Installer une version de [WowUp](https://wowup.io/) compatible WoW Forever.
2. Sélectionner l’installation **WoW Forever**.
3. Ouvrir **Get Addons → Install from URL** et coller **https://github.com/IronmanLM/DeliriumBank**.
4. Installer Delirium Bank puis relancer complètement WoW pour une première installation.

Les mises à jour sont obtenues depuis les versions publiées du dépôt. Ne pas utiliser les archives « Source code » générées par GitHub : utiliser l’archive `DeliriumBank-<version>-forever.zip` jointe à la release.

Dépôt : https://github.com/IronmanLM/DeliriumBank. Aucun projet CurseForge n’est nécessaire. Un dépôt GitHub public reste consultable par toute personne qui en connaît l’adresse.

## Utilisation

`/deliriumbank` ouvre la fenêtre. Les sections sont **Sacs, Banques, Commandes, Courrier, Configuration**. Configuration reste en dernier.

- `/deliriumbank config` : réglages, fenêtre conservée en combat et partage par emplacement.
- `/deliriumbank courrier` : notifications et en-têtes disponibles ; montants inconnus si le jeu ne les transmet pas.
- Le partage des nouveaux personnages est désactivé par défaut. Quand il est activé, chaque sac/onglet à transmettre doit aussi être coché. La connexion recherche automatiquement les relevés déjà partagés par les membres présents ; le bouton Synchroniser permet de relancer cette recherche. Les membres équipés de l’addon voient les emplacements explicitement partagés sur le canal de guilde.
- Le stock de Grandgourou Skippy conserve son partage existant. L’installation de l’addon sur un autre PC n’installe aucun service Discord ou synchronisation externe.
- Les tissus utilisent une base externe intégrée : les pourcentages peuvent différer du butin réel sur Forever.

Aucune préférence, aucun relevé de banque ou courrier personnel n’est inclus dans le ZIP. Les réglages sont conservés par WoW dans ses SavedVariables.

## Développement et versions

```powershell
npm ci --ignore-scripts
npm test
./tools/build-wowup-release.ps1 -Tag v1.9.21.a
```

Le script lit la version et l’interface dans `addon/DeliriumBank/DeliriumBank.toc`, vérifie tous les fichiers chargés et crée :

- `dist/DeliriumBank-<version>-forever.zip` : un seul dossier `DeliriumBank/` à la racine ;
- `dist/release.json` : métadonnées WowUp, `flavor: forever`, interface `16001` ;
- un fichier de contrôle SHA-256.

Pour une nouvelle version, mettre à jour le TOC, le diagnostic dans `DeliriumBank.lua`, l’attendu du test smoke et `CHANGELOG.md`, puis créer un tag `v<version>`. Le modèle de workflow est fourni dans `tools/github-release-workflow.example.yml` ; il peut être activé ultérieurement avec une autorisation GitHub permettant les workflows. Actuellement, publier une release GitHub avec le ZIP, release.json et le fichier SHA-256 générés. WowUp ignore les brouillons : les mises à jour deviennent accessibles après publication de la release.

Pour la première publication, suivre `PUBLICATION.md`.

## Sources et licences des données

Les notices et licences des données ForeverDB sont conservées dans `addon/DeliriumBank/licenses/`. La provenance exacte figure dans [CLOTH-DATA-SOURCES.md](addon/DeliriumBank/CLOTH-DATA-SOURCES.md). Le script `tools/update-cloth-data.mjs` permet de régénérer l’extraction. Ces notices concernent les données tierces ; elles ne constituent pas une déclaration de licence générale du code original de l’addon.

Guide officiel : [installation depuis une URL dans WowUp](https://wowup.io/guide/get-addons/overview).

## Dépeçage

Dans Configuration, activez les icônes de dépeçage. Le seuil minimum et l’affichage des taux sont indépendants des tissus. Les données intégrées ForeverDB proviennent de sa table de dépeçage, avec une couverture partielle de 410 créatures et 28 matériaux. Les taux sont indicatifs et ne vérifient pas votre compétence. Après mise à jour en 1.9.21.a, relancez complètement le jeu.

## Organiser les sacs

Configuration > Organisation des sacs : choisir Catégories. Le cadenas de l’onglet Sacs active le mode épinglage : cliquer sur les cases à réserver puis désactiver le cadenas pour utiliser les objets. Les réservations sont propres au personnage et concernent les cases, même vides. Le classement est visuel ; les objets restent dans leurs emplacements réels. Le tri physique Blizzard est bloqué tant que des réservations existent. Les quêtes, le butin, les objets gris et les places libres ont leurs propres groupes. L’ordre peut être choisi par nom, qualité ou type.

Diagnostic local du remplacement : reproduire le problème puis /reload ; les informations techniques sont enregistrées dans DeliriumBankPrivate et ne sont pas publiées à la guilde ou au bot.
