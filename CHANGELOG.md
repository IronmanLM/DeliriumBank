# Délirium Bank 2.1.2

- **Crafts : mélange des composants corrigé.** Les composants déjà présents dans les sacs sont combinés avec ceux à fabriquer. Quand toute la chaîne peut être réalisée depuis les sacs, elle est préférée à un retrait d’intermédiaires en banque. Les besoins restants se recalculent après les fabrications et conversions manuelles.
- **Courrier dans une fenêtre indépendante**, déplaçable et redimensionnable : les sacs peuvent rester ouverts pour ajouter les pièces jointes.
- **Infobulle sur le nom des recettes** : composants pour un lot, rendement et matériel requis lorsqu’ils ont été relevés. Actualisez les recettes pour compléter les anciens relevés.
- **Correction de l’erreur Lua du module tissus/cuir** lors de l’ouverture de l’interface avec une cible dont l’identifiant est protégé (issue nº 1).
- **Rapports de bug** : bouton « Copier le rapport » et explications pour transmettre le diagnostic au responsable sans compte GitHub. La publication directe d’une issue nécessite toujours une connexion GitHub.

Validation : suite complète de tests réussie. Test réel du craft sur Solange : 3 barres de cuivre existantes + 12 fabriquées, 15 barres d’étain fabriquées, puis 15 lots donnant 30 barres de bronze, sans retrait en banque. Courrier indépendant testé en jeu avec ajout et restitution de pièces jointes. Le cas du GUID protégé est couvert par un test simulé ; sa confirmation sur le personnage du signalement reste attendue.

Mise à jour : **WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour**, puis `/reload` dans WoW.


# Délirium Bank 2.1.1

- Les compétences du familier actuel que le chasseur doit encore apprendre sont affichées près de son portrait. L’infobulle indique le nom, le rang et la marche à suivre.
- Chaque icône disparaît lorsque TrainerSpells confirme l’apprentissage du rang par le chasseur. Posséder un familier connaissant la compétence ne suffit pas à la déclarer apprise.
- Placement corrigé : les icônes apparaissent après celle de satiété, sans la recouvrir.
- Actualisation lors du changement de familier et de ses compétences. L’affichage suit l’option « Compétences de bêtes manquantes » et nécessite TrainerSpells Forever.

Validation : tests automatisés du grimoire moderne et ancien, des rangs appris, du changement de familier et de l’espacement ; présentation confirmée en jeu par Mikael.

Mise à jour : **WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour**, puis `/reload` dans WoW.


# Délirium Bank 2.1.0

- Courrier interactif : réception, recherche, lecture, réponse, récupération et préparation d’envois avec contacts, pièces jointes et champs Or/Argent/Cuivre. Bouton Délirium dans la boîte Blizzard et remplacement facultatif dans Configuration. Avec TSM, passer d’abord sur WoW UI.
- Outils courrier : règles personnelles pour préparer l’envoi de l’excédent d’or, d’équipements désenchantables non liés ou de composants/patrons par métier, avec filtres. Les règles préparent un brouillon ; l’envoi nécessite toujours validation.
- Configuration enregistrée séparément pour chaque personnage, y compris les options et la position de fenêtre. Les anciens réglages sont conservés à la migration.
- Partages en jeu limités aux membres de la guilde actuelle, avec caches séparés par guilde et royaume. Seuls les emplacements explicitement partagés sont visibles.
- Chasseur : option « Compétences de bêtes manquantes » affichant à gauche du nom des créatures les compétences non apprises. Installer **TrainerSpells Forever récent**, ouvrir **Dressage des bêtes** pour initialiser les connaissances, puis activer l’option dans Configuration. Les barres de nom ennemies doivent être visibles. Correction du suivi automatique des icônes sur Forever. Le démoniste n’est pas encore inclus.
- Recettes : symboles distincts et espacés pour les difficultés (+ orange, ! jaune, ~ vert, - gris, ? inconnue), avec filtre dédié.
- Correction du Maj-clic pour diviser les piles et de la barre étirée lors du retour aux métiers Blizzard.
- Diagnostic des erreurs et proposition de rapport GitHub prérempli : prévisualisation et publication manuelles par le joueur, sans envoi automatique depuis le jeu.

Validation : suite automatisée complète ; essais en jeu du courrier, de la division de piles, des marqueurs de recettes et du suivi des icônes chasseur après rechargement. Les opérations de courrier non disponibles pendant les essais réels sont couvertes par simulation.

Mise à jour : **WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour**, puis `/reload` dans WoW. Si la mise à jour tarde, relancer la recherche après quelques minutes.


# Délirium Bank 2.0.3

- Les besoins en composants sont recalculés avant le premier lot fabriqué pour tenir compte des composants intermédiaires récupérés après préparation. Exemple : deux rouleaux runiques déjà disponibles sur quatre réduisent le besoin à dix étoffes, au lieu de vingt. La progression d’une fabrication commencée est conservée.
- Correction de l’affichage du niveau de Secourisme sur Forever.
- Nouvelle icône de Mes crafts : marteau et maillet croisés, comme dans le menu des métiers.

Validation : suite de tests complète, dont acquisition partielle ou complète des rouleaux avant fabrication et conservation des étapes commencées. Icône validée en jeu par Mikael.

Mise à jour : WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour, puis `/reload` dans WoW.


# Délirium Bank 2.0.2

- Mes crafts affiche les métiers et leurs niveaux actuel/maximum sur trois colonnes : métiers principaux ; Cuisine et Pêche ; Secourisme.
- Le bouton **Actualiser les recettes** est déplacé sous Secourisme. Le compteur de recettes et la mention du défilement sont retirés.
- Prise en compte de l’apprentissage de nouvelles recettes et initialisation du métier depuis le menu de Délirium, sans désactiver le remplacement de l’interface Blizzard.

Validation : tests automatisés complets et vérification de la présentation et des niveaux en jeu. Sélection de Travail du cuir et présence des deux nouvelles recettes vérifiées lors des essais locaux.

Mise à jour : WowUp → Mes addons → actualiser → Mettre à jour, puis `/reload` dans WoW.


# Délirium Bank 2.0.1

- Les quantités à fabriquer et les trois colonnes de disponibilité sont désormais exprimées en lots : saisir 2 pour une recette à 200 balles prépare 400 balles. Le récapitulatif indique le total produit.
- Infobulle complète de l’objet au survol des miniatures dans les recettes, le récapitulatif et les étapes.
- Bouton Liste des composants déplacé en bas à droite, avec un espace réservé sous les recettes ; il disparaît sur les pages suivantes.
- Étapes de fabrication renommé Fabriquer ; ce bouton disparaît sur la page de fabrication.
- Conservation des plans et sélections existants lors de la mise à jour.

Validation : tests automatisés et essais en jeu, dont sélection de deux lots de balles, récapitulatif de 400 balles, infobulles, retrait des composants et passage à la page de fabrication.

Mise à jour : WowUp → Mes addons → actualiser → Mettre à jour, puis `/reload` dans WoW.


# Délirium Bank 2.0.0

## Nouveau : Mes crafts

- Liste des recettes mémorisées, recherche, menus de métiers et défilement à la molette.
- Trois disponibilités : sacs ; sacs + banque personnelle + coffre de guilde ; ces sources + sacs partagés des membres.
- Sélection de plusieurs recettes, quantités et maximum réalisable, avec réservation commune des composants pour éviter les doubles comptes.
- Prise en compte des sous-recettes connues, des composants intermédiaires déjà disponibles et des surplus.
- Liste des composants à réunir, puis retrait des quantités nécessaires lorsque la banque personnelle ou le coffre de guilde est ouvert et accessible.
- Étapes de fabrication ordonnées, vérification des composants, outils et postes requis ; lancement des lots d’une étape par le bouton Créer.
- Conservation des plans inachevés ; nettoyage des plans terminés en quittant l’onglet. Bouton Reset et confirmation avant de remplacer un plan inachevé.
- Remplacement facultatif de l’interface des métiers Blizzard, indépendant du remplacement des sacs. La fenêtre native reste masquée au changement d’onglet lorsque le remplacement est actif.

Les recettes doivent avoir été relevées au moins une fois en ouvrant chaque métier. Les retraits respectent les droits du coffre et les places disponibles ; la fabrication nécessite les composants dans les sacs et les prérequis du jeu. Le passage à une autre étape demande un clic. Les recettes à variantes de qualité et les enchantements sans objet produit utilisent l’interface native.

Validation : tests automatisés complets et essais réels en jeu, dont retrait de composants, fabrication, progression, nettoyage de liste, Reset, confirmation de remplacement et choix Blizzard/Délirium.

## Mise à jour

Dans WowUp → Mes addons, actualiser la liste puis mettre à jour Délirium Bank. Taper `/reload` dans WoW après installation.


# Delirium Bank 1.9.22

- Correction du double affichage des sacs Blizzard et Délirium au clic sur les icônes de sacs.
- Ouverture et fermeture fiables pour les clics rapprochés ou espacés ; annulation des demandes natives différées après une fermeture volontaire.
- Gestion des gestes souris sans remplacer les scripts natifs, sans bouton transparent et sans dépendre de wrappers sécurisés inactifs sur les boutons non protégés.
- Compatibilité avec la détection des gestionnaires de sacs Offhand, en conservant ses positions et préférences.
- Les clics modifiés, le dépôt sur les sacs et le fonctionnement natif en combat sont conservés.

Validation : suite automatisée complète et essais dans WoW en mode étendu Offhand (sacs normaux, sac à dos, composants, clics espacés, double-clic et touche B). Correctif validé par Mikael avant publication.

# Delirium Bank 1.9.21

- Le clic droit sécurisé couvre désormais les objets de quête, divers, consommables et conteneurs ouvrables, en plus des recettes. Cela vise notamment les commissions et caisses détournées.
- Les contextes de vente, banque, coffre de guilde, courrier, échange et hôtel des ventes conservent leurs clics natifs ; actualisation après les changements de panneau.
- Aucun appel Lua direct à UseContainerItem pour ces actions ; ciblage par sac et case via SecureActionButtonTemplate.

Validation : suite complète et scénarios simulés des catégories concernées, des transferts et du combat. Utilisation effective des commissions et caisses à confirmer dans WoW après mise à jour.

# Delirium Bank 1.9.20

- Numéro de version affiché au bas de la colonne du menu, sous les icônes.
- Version chargée partagée par le diagnostic et la fenêtre ; hauteur minimale adaptée pour éviter le chevauchement avec Fermer.

Validation : suite complète des tests réussie.

# Delirium Bank 1.9.19

- Organisation visuelle facultative : épinglés, quêtes, butin, mauvaise qualité et places libres ; composants et clés restent à droite.
- Cadenas pour réserver des emplacements par personnage, y compris les cases vides. Le classement conserve les vrais emplacements et bloque le tri physique Blizzard tant que des cases sont épinglées.
- Ordre des catégories réglable par nom, qualité ou type ; mode classique conservé par défaut.
- Prise en compte des boutons de sacs créés par MainMenuBarBagManager ; diagnostic privé des cadres visibles et des actions bloquées, enregistré au rechargement.

Validation : suite complète, réservations, ordre des catégories, priorité des quêtes, accès natif et diagnostic simulés. Le double affichage signalé avec Offhand reste en cours de diagnostic dans le client.

# Delirium Bank 1.9.18

- Clic gauche simple sur les icônes de sacs : interception sécurisée avant le script Blizzard et ouverture directe de Délirium.
- Sac à dos, sacs personnels et sac de composants couverts, sans déplacer ni recouvrir les boutons Offhand.
- Script natif conservé pour le combat, le clic droit, les modificateurs, le dépôt avec un objet au curseur et la désactivation du remplacement.

Validation : suite complète ; aucun clic natif exécuté lors des ouvertures Délirium simulées, vérification des exceptions et absence de wrappers dupliqués. Vérification réelle en mode Offhand après /reload.

# Delirium Bank 1.9.17

- Le remplacement vérifie la visibilité réelle des sacs Blizzard et masque les cadres encore visibles après CloseAllBags.
- Pendant que Délirium est affiché hors combat, une vérification légère couvre les restaurations tardives sans changer l’onglet choisi.
- Les bascules des boutons de sacs qui affichent les conteneurs natifs deviennent des ouvertures Délirium.
- Accès explicite aux sacs Blizzard conservé ; conteneurs de banque et cadres en combat exclus du masquage.

Validation : suite complète, fermeture native inefficace, restauration tardive, navigation, accès natif explicite, banque et combat simulés. Vérification réelle en mode Offhand à effectuer après /reload.

# Delirium Bank 1.9.16

- Ouverture du coffre de guilde : conservation des sacs Délirium au lieu d’une bascule vers Blizzard.
- Prise en charge des appels C_Container et fermeture des sacs avec le propriétaire qui les a ouverts.
- Les événements de coffre regroupent les bascules automatiques en une ouverture ; une fermeture immédiate annule la demande.

Validation : suite complète, API conteneurs, réservation par panneau, bascules, interactions modernes et désactivation simulées. Vérification réelle au coffre à effectuer après /reload.

# Delirium Bank 1.9.15

- Le clic droit simple pour apprendre une recette utilise SecureActionButtonTemplate ciblé sur sa case, sans appel Lua à UseContainerItem.
- Clic gauche et déplacement natifs conservés ; la vente chez le marchand reste native.
- Protection des changements de fenêtre et d’onglet en combat lorsque des actions sécurisées sont présentes.

Validation : suite complète et vérification simulée des attributs sécurisés, du ciblage, de la vente et du retrait de recette. Apprentissage effectif à vérifier dans le client WoW.

# Delirium Bank 1.9.14

- Icônes de dépeçage sur les créatures connues : cuirs, peaux et écailles.
- Activation, seuil minimum inclusif et affichage des taux réglables indépendamment des tissus.
- Les taux rejoignent le bloc sous l’infobulle sans modifier son contenu natif.
- Extraction de D.skin de ForeverDB : 410 créatures et 28 matériaux, provenance et licences conservées. Couverture partielle ; ne vérifie pas la compétence de dépeçage du joueur.

Validation : suite complète, données réelles de cuir léger, seuils, réglages indépendants et conservation de l’infobulle native. Relancer WoW pour charger le nouveau fichier de données.

# Delirium Bank 1.9.13

- Les ouvertures automatiques imbriquées, notamment celles des métiers, conservent Délirium au lieu de basculer sa fermeture.
- Prise en charge des conteneurs Blizzard montrés directement et des fermetures individuelles.
- Les ouvertures répétées ne désactivent plus le remplacement pour la session.
- Accès Blizzard explicite, désactivation et comportement natif en combat conservés.

Validation : suite complète et scénarios simulant les appels imbriqués, huit ouvertures rapprochées, ouvertures directes, désactivation et combat.

# Delirium Bank 1.9.12

- Bouton Fermer sous Configuration dans la barre latérale.
- Hauteur minimale adaptée pour garder le bouton accessible.

# Delirium Bank 1.9.11

- Icône de minicarte : clic gauche pour ouvrir ou fermer, clic droit pour la configuration.
- Position de l’icône mémorisée ; déplacement par glisser et compatibilité avec les tiroirs de boutons.

Validation : ouverture, fermeture depuis les banques, configuration, déplacement, position et comportement en combat testés.

# Delirium Bank 1.9.10

- Recherche automatique des relevés des membres déjà présents à la connexion et à l’entrée dans la guilde.
- Les demandes de synchronisation ne coupent plus les relevés fragmentés en cours d’envoi.
- Les changements d’autorisation continuent d’annuler immédiatement les fragments qui ne doivent plus être partagés.
- Les réglages existants sont conservés ; la configuration indique Oui · vide si le partage est activé sans emplacement sélectionné.

Validation : échanges réciproques entre deux clients simulés, arrivée après le premier envoi, demande pendant un relevé fragmenté, retrait et exclusions.

# Delirium Bank 1.9.9

- Sacs regroupés ou séparés : dix cases par ligne ; composants et trousseau à droite, monnaie affichée.
- Banques : quatorze cases par ligne, onglets de guilde, stock de Skippy et banque personnelle.
- Commandes partagées entre membres de Délirium équipés de l’addon.
- Configuration : partage sélectif par personnage, choix des sacs et onglets, maintien de la fenêtre en combat.
- Courrier : notifications à distance, informations disponibles en cache, lu/non lu et argent joint, contre-remboursement distinct.
- Couleur de l’icône Courrier pour les nouvelles arrivées, acquittée à l’ouverture de l’onglet.
- Tissus : icônes sur les ennemis connus et taux dans un cadre attaché à l’infobulle, sans modifier son contenu.
- Taille et position de la fenêtre mémorisées.

Tests automatisés en environnement Lua simulé. La vérification visuelle de chaque fonction reste à effectuer dans le client WoW Forever.
