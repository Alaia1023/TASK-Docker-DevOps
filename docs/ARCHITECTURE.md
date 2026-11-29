# Architecture et règles métier

```mermaid
flowchart LR
  U[Client / Travailleur / Modérateur] --> F[Flutter et Provider]
  F -->|JSON et token Bearer| L[API Laravel]
  L --> A[Sanctum et compte actif]
  A --> D[Services métier et autorisations]
  D --> S[(SQLite)]
  D --> N[Conversations et notifications]
  D --> M[Modération et audit]
```

## Autorisations

- Les droits sont contrôlés côté API. Un compte ordinaire ne peut pas se déclarer
  administrateur ni modifier sa suspension.
- Un brouillon est réservé à son client. La sélection d'une offre est
  transactionnelle : un seul travailleur est retenu et les autres offres sont
  refusées.
- Le chat s'ouvre après sélection ou acceptation d'un intérêt marketplace.
  Seuls ses participants lisent et envoient des messages.
- Seul le client clôture la mission. Chaque participant peut ensuite publier une
  évaluation unique.
- Après attribution, l'annulation nécessite l'accord de l'autre partie. Un refus
  ouvre un litige que la modération peut résoudre par annulation ou reprise.
- Le blocage empêche les nouvelles interactions dans les deux sens. La suspension
  révoque les sessions et empêche une nouvelle connexion.

## Réutilisation d'une mission

`POST /tasks/{id}/reopen` crée un nouveau brouillon à partir d'une mission close,
sans reprendre les participants, candidatures, conversations ou évaluations.
La mission d'origine reste consultable avec son historique.

## Données et communications

La base locale est `backend/database/database.sqlite`. Les photos sont validées,
stockées dans le disque public Laravel et servies par une route contrôlée.

Les écrans concernés interrogent messages et notifications toutes les cinq
secondes. Les tokens restent uniquement en mémoire ; recharger l'application
demande une nouvelle connexion. Le score de risque est un indicateur explicable
de modération, pas une prédiction entraînée.

La commande `php artisan task:escalate-cancellations` traite les demandes sans
réponse depuis 48 heures. Son exécution périodique doit être planifiée.
