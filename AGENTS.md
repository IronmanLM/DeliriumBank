# Délirium Bank : versions et publication

- Instruction explicite de Mikael du 8 décembre 2026 : ne publier une nouvelle version que lorsqu’il confirme que le résultat est bon.
- Versions publiques pour WowUp : `majeure.mineure.correctif`, par exemple `1.9.21`.
- Versions de travail locales : version publique de référence suivie d’un suffixe alphabétique, par exemple `1.9.21.a`, puis `.b`, `.c`, etc.
- Afficher la version de travail complète dans le menu en jeu et dans les diagnostics. Garder le TOC, `ns.Version` et les vérifications de version cohérents.
- Installer et tester les corrections localement, sans créer de release GitHub, pousser de tag de publication ni modifier la distribution WowUp avant confirmation explicite de Mikael.
- Préparer les fichiers et les tests nécessaires avant cette confirmation. Une fois la publication confirmée, retirer le suffixe de travail et attribuer le prochain numéro public approprié.
- Les suffixes de travail ne doivent jamais être publiés dans WowUp.

La dernière version publique à la création de cette règle est `1.9.21`. Les essais locaux `1.9.22` et `1.9.23` n’ont pas été publiés.
