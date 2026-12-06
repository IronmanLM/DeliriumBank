# Publier une version

Dépôt public : https://github.com/IronmanLM/DeliriumBank

1. Mettre à jour la version du TOC, le diagnostic dans DeliriumBank.lua, le test smoke et CHANGELOG.md.
2. Exécuter npm test puis ./tools/build-wowup-release.ps1 -Tag vVERSION.
3. Envoyer les modifications et le tag vVERSION sur GitHub.
4. Créer une release publiée pour ce tag et joindre le ZIP Forever, release.json et sa somme SHA-256.
5. WowUp propose alors la mise à jour aux utilisateurs qui ont installé depuis l’URL du dépôt.

Le modèle tools/github-release-workflow.example.yml peut automatiser les tests et créer des releases brouillon lorsqu’une autorisation de workflow est disponible. Il n’est pas actif dans ce dépôt.

Ne jamais ajouter le bot, ses déploiements, un relevé de compte WoW ou des paramètres privés. Aucun projet CurseForge n’est nécessaire.
