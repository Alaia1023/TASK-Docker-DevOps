# TASK

Application de mise en relation entre clients et travailleurs indépendants.
Les clients publient des missions ; les travailleurs proposent leurs services.
La sélection d'une offre ouvre une conversation privée pour suivre le travail,
puis les participants peuvent s'évaluer après sa clôture.

## Fonctionnalités

- Comptes client et travailleur, profil, photo et portfolio.
- Missions, brouillons, recherche, filtres, favoris et candidatures.
- Sélection d'un travailleur, messagerie, clôture et évaluations mutuelles.
- Marketplace de services et demandes d'intérêt.
- Annulations, litiges, signalements et espace de modération.
- Notifications, thèmes clair et sombre, interface adaptée au mobile.

## Structure

| Dossier | Contenu |
|---|---|
| `backend/` | API Laravel 12, Sanctum, migrations SQLite et tests |
| `mobile/` | Sources Flutter Android, iOS et web |
| `docs/` | Installation, API, architecture et validation |
| `web/` | Application web compilée, incluse dans le paquet Windows |
| `tools/php/` | PHP portable, inclus dans le paquet Windows |

## Démarrer

**Depuis GitHub :** suivre [INSTALLATION_GITHUB.md](docs/INSTALLATION_GITHUB.md).
Les dépendances installées, les fichiers `.env`, la base locale, PHP portable et
la compilation web ne sont pas versionnés.

**Depuis le paquet Windows complet :** extraire le dossier puis ouvrir
`LANCER_TASK.cmd`. Le lanceur initialise la base si nécessaire et ouvre
`http://127.0.0.1:3000`, avec l'API sur le port 8000. `ARRETER_TASK.cmd` arrête les
serveurs de l'application. Une base existante est conservée.

Comptes fictifs pour la démonstration locale, mot de passe `TaskDemo2026!` :

| Rôle | Identifiant |
|---|---|
| Client | `client@task.test` |
| Travailleur | `worker@task.test` |
| Modération | `admin@task.test` |

Ces comptes et les serveurs HTTP de développement sont destinés à un usage local.

## Documentation

- [Installation et commandes de test](docs/INSTALLATION_GITHUB.md)
- [Architecture et règles métier](docs/ARCHITECTURE.md)
- [Contrat de l'API](docs/API_CONTRACT.md)
- [Parcours de démonstration](docs/DEMONSTRATION.md)
- [Couverture fonctionnelle](docs/COUVERTURE_FONCTIONNELLE.md)
- [Résultats et limites des vérifications](docs/VALIDATION.md)
