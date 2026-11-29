# Couverture fonctionnelle

Références fonctionnelles : parcours Contactly, pages 1–5, et présentation TASK.

| Cas d'utilisation | Fonctionnalités |
|---|---|
| UC-01 — Inscription et rôle | Compte client, activation du profil travailleur, authentification et profil |
| UC-02 — Publier une mission | Brouillon privé, budget, délai, catégorie, localisation et modification avant attribution |
| UC-03 — Rechercher et postuler | Recherche, filtres, favoris, offre et retrait avant sélection |
| UC-04 — Sélection et chat | Sélection unique, refus des autres offres et conversation privée |
| UC-05 — Clôture et évaluation | Démarrage, clôture par le client et avis mutuels après clôture |
| UC-06 — Marketplace | Services, vues, demandes d'intérêt, acceptation/refus et chat |
| UC-07 — Annulation et litige | Annulation directe avant attribution, accord mutuel ensuite et arbitrage |
| UC-08 — Signalement | Signalements de contenu ou d'utilisateur, blocage et modération |
| UC-09 — Profil et notifications | Profil, photo, portfolio, changement de mode, thèmes et notifications |
| Réutiliser une mission close | Nouvelle copie en brouillon sans transfert de l'ancien suivi |
| Administration | Synthèse, signalements, litiges, journal d'audit et suspension des comptes |

## Périmètre

L'authentification utilise l'email et le mot de passe ; le téléphone est une
information de profil. Les communications sont internes à l'application, avec
actualisation automatique toutes les cinq secondes. La photo est un fichier
validé et le portfolio un lien de profil.

Les montants des missions et offres sont enregistrés ; aucun paiement réel,
SMS ou email transactionnel n'est exécuté. Les résultats de test et les limites
de validation figurent dans [VALIDATION.md](VALIDATION.md).
