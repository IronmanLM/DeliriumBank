# Données de tissu

## Dépeçage

`SkinningData.lua` provient exclusivement de la table `D.skin` de la même révision ForeverDB citée ci-dessous : 410 types de créatures et 28 matériaux (cuirs, peaux, écailles et autres produits de dépeçage). Le butin normal `D.drop` n’est pas utilisé pour déduire qu’une créature peut être dépecée. Les taux sont conservés sur 10 000 ; un taux absent ou nul reste inconnu. Les données ne vérifient ni le métier ni la compétence du joueur et leur couverture est partielle.

Régénération : `node tools/update-skinning-data.mjs`. Même provenance et mêmes licences que les tissus, sans dépendance à un addon installé ou à Internet pendant le jeu.

Source : https://github.com/foreverfraddons/forever-db/tree/de3fb251c973356283d329585dca3a4c47e48cc1

Extraction de la table drop de ForeverDB Full, pour les objets 2589, 2592, 4306, 4338, 14047, 14256, 3182, 4337, 10285. 2711 types de créatures. Les probabilités sont conservées sur 10 000. Le jeu peut différer des bases historiques fusionnées ; une icône indique un butin possible, pas garanti.

Données dérivées sous GPL-3.0, notices intégrales dans licenses/. Certaines observations Forever proviennent des contributeurs Drop Tables (https://github.com/valcheffnet/DropTables), Efficient Games (https://efficient.games), Everloot (https://everloot.app) et Blackthornes Farmer ; détails et licences dans LICENSE-DATA.txt. Aucun code de ces addons n’est repris.

Régénération : node tools/update-cloth-data.mjs (nécessite Internet ; relire la provenance et les licences si la source change). Le script du projet et le fichier Lua constituent la forme source de cette extraction.
