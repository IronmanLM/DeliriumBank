# Délirium Bank 2.1.6

- **Clic droit dans les sacs en combat** : une action sécurisée est préparée pour chaque emplacement avant le combat, y compris les cases vides et les objets non encore identifiés. La couche du cadenas est masquée en combat pour laisser passer les clics. L'utilisation reste soumise aux règles du jeu.
- **Bordereaux liés au craft** : sélectionner une commande d'objets puis « Préparer le craft » prépare la liste des composants et les étapes, et prend la commande en charge si elle est libre. Les quantités demandées sont des objets : 400 balles produites par lots de 200 préparent deux lots. Calcul des sous-recettes et utilisation des sacs, de la banque personnelle et du coffre de guilde.
- **Protection du plan en cours** : confirmation avant remplacement, reprise du même bordereau sans perdre la progression, refus si une recette manque ou si un autre artisan a pris la commande. Dépôt et réception restent à déclarer manuellement ; chaque étape de fabrication conserve son bouton.
- **Catégories des sacs** : compteurs de places libres sur la ligne des titres et en-têtes plus compacts. Nouvelle catégorie « Objets liés », après les objets épinglés et de quête, qui gardent leur priorité.
- **Cadenas plus visible** : bouton et icône agrandis, contour doré et état actif plus marqué.

Validation : suite complète du projet et tests des sources distribuées réussis. Tests simulés des clics en combat, des priorités de catégories et de la conversion des commandes en plans de craft, avec sous-recettes, stocks mixtes, confirmation et restauration après échec. La résolution du blocage intermittent en combat, le glisser-déposer/suppression et le parcours d'un vrai bordereau restent à confirmer en jeu ; les tests ne reproduisent pas les restrictions internes du client WoW.

**Mise à jour :** WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour Délirium Bank, puis `/reload` hors combat. Le menu doit afficher **2.1.6**.


# Délirium Bank 2.1.5

- **Deux types de demandes** : objets à faire fabriquer et listes de composants recherchés.
- **Catalogue des artisans de la guilde** : produits regroupés par métier, recherche par objet, métier ou artisan, puis sélection vers un brouillon de commande.
- **Présentation lisible en colonnes** : objets et artisans séparés, texte agrandi, lignes alternées et filtre par métier. Un produit connu par plusieurs artisans n'apparaît qu'une fois par métier ; leurs noms sont regroupés et détaillés au survol.
- **Catalogue des composants par métier** : accessible depuis le formulaire Composants. Un composant commun figure dans chaque métier qui l'utilise, une seule fois dans chaque liste. Recherche, filtre et sélection vers une demande ; les listes proviennent des recettes relevées, elles ne constituent pas une base exhaustive du jeu.
- **Besoins dans les infobulles** : les demandes de composants actives ajoutent « Need par Nom : quantité », sans remplacer les informations de l'objet. Le signalement s'arrête au dépôt déclaré, à la réception ou à l'annulation ; les quantités indiquent la demande initiale.
- **Partage limité à la guilde courante**, avec synchronisation du catalogue et conservation des relevés reçus. Le catalogue ne garantit pas la disponibilité immédiate des artisans.
- **Croix pour effacer les recherches** dans les sacs, banques, crafts, courriers et le catalogue.
- **Correctif de déplacement en combat** : arrêt et sauvegarde des fenêtres différés jusqu'à la sortie du combat pour éviter l'appel bloqué StopMovingOrSizing.

**Important :** les participants doivent mettre l'addon à jour pour échanger les nouveaux bordereaux. Ouvrez vos métiers pour relever les recettes, puis Bordereaux → Artisans → Synchroniser. Sélectionner un produit prépare un brouillon ; le bouton Publier reste nécessaire pour transmettre une demande.

Validation : suite complète de tests réussie, échanges entre clients simulés, besoins en infobulle, séparation des guildes, composants communs à plusieurs métiers et absence de doublons internes. En jeu : catalogue de 143 produits et 138 entrées composant/métier, recherche, effacement, filtre Ingénierie (93 produits), défilement, sélection vers le formulaire et envoi du catalogue vérifiés. Réception et infobulles entre deux vrais joueurs, ainsi que le cas de déplacement en combat, restent à confirmer.

**Mise à jour :** WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour Délirium Bank, puis `/reload` dans WoW. Le menu doit afficher **2.1.5**.


# Délirium Bank 2.1.4

- **Sacs spécialisés séparés** : les sacs d'âmes des démonistes, les carquois et les gibernes apparaissent chacun dans une section à droite, sous le sac de composants.
- **Quatre cases par ligne**, avec le compteur de places libres. Le trousseau et la monnaie se placent en dessous.
- Cette séparation s'applique en mode regroupé, séparé et par catégories, même lorsque le sac spécialisé est vide. Elle conserve les emplacements réels et les boutons d'objets existants.

Validation : tests automatisés réussis pour les trois types de sacs, les cases vides, les compteurs, les modes de présentation et le remplacement d'un sac équipé. Affichage d'une giberne de huit cases vérifié en jeu : deux lignes de quatre, quatre piles de munitions, quatre places libres, trousseau et monnaie en dessous. Carquois et sacs d'âmes couverts par les tests simulés ; leur présentation n'a pas encore été vérifiée sur un personnage équipé.

**Mise à jour :** WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour Délirium Bank, puis `/reload` dans WoW. Le menu doit afficher **2.1.4**.


# Délirium Bank 2.1.3

- **Conversion des essences dans les sacs** : les essences convertibles utilisent explicitement le bouton sécurisé au clic droit, même si leur sort d'utilisation n'est pas encore chargé dans le cache. Couvre les essences inférieures et supérieures de magie, astrale, mystique, néant et éternelle.
- **Pierres de feu de démoniste** : les quatre rangs utilisent le bouton sécurisé même avec un classement d'équipement hérité ou des données de sort incomplètes.
- **Utilisation après fermeture des panneaux** : un sous-panneau de courrier resté marqué affiché dans une fenêtre fermée ne désactive plus l'utilisation sécurisée des objets.
- **Division des piles** : la quantité maximale proposée par le dialogue natif est acceptée ; le contenu de la case est revérifié avant la division. Diagnostic local enrichi pour les problèmes d'ouverture du dialogue.
- **Compatibilité du chargement** : un événement de métier absent du client n'interrompt plus l'installation des événements suivants ni le diagnostic des actions bloquées.

Validation : suite complète de tests automatisés réussie, dont les dix essences avec un cache de sort vide, les transferts en banque et les clics modifiés. Division partielle, regroupement et division de pile entière vérifiés en jeu pendant la préparation. La conversion réelle chez l'utilisatrice ayant signalé le blocage et l'application de la pierre de feu sur une arme restent à confirmer après mise à jour ; cette version ne prétend pas résoudre toutes les erreurs en combat.

**Mise à jour :** WowUp → Mes addons → Rechercher les mises à jour → Mettre à jour Délirium Bank, puis `/reload` dans WoW. Vérifiez que le menu affiche **2.1.3**.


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
