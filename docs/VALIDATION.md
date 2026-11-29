# Validation — 29 novembre 2026

## Environnement

PHP 8.3.37, Laravel 12.74.0, Sanctum 4.5.0 et PHPUnit 11.5.58.
Flutter 3.50.1 et Dart 3.14.0. Les versions des dépendances sont verrouillées dans
`composer.lock` et `pubspec.lock`.

## Résultats

| Vérification | Résultat |
|---|---|
| Tests backend | 28 tests, 837 assertions réussies |
| Parcours HTTP réel | 53 requêtes, 106 assertions réussies |
| Tests Flutter | 12 tests réussis |
| Analyse Flutter | Aucune erreur ni avertissement ; 15 informations de dépréciation Material |
| Compilation Flutter web release | Réussie, ressources du moteur livrées localement |
| Audit des dépendances Composer | Aucun avis de vulnérabilité ou paquet abandonné signalé lors du contrôle |

Le backend vérifie l'authentification, les rôles, les brouillons privés, les
droits sur les mutations, la sélection unique, les conversations, les avis,
les annulations/litiges, la marketplace, les blocages, les notifications et la
suspension des comptes. Le délai d'escalade est testé avec des dates contrôlées.

Le parcours HTTP utilise trois comptes fictifs supplémentaires et leurs propres
missions ; leurs tokens sont révoqués en fin de parcours.

## Contrôles d'interface

Le parcours client–travailleur a été exécuté avec l'API réelle : publication,
candidature, sélection, chat, démarrage et clôture. La connexion, le tableau de
bord, les missions, la marketplace, le profil, la modération et le thème sombre
ont également été vérifiés.

Les formulaires sont testés aux largeurs 360, 800 et 1440 pixels. Les contrôles
finaux dans le navigateur utilisent les vues 1440×1000 et 390×844, sans
débordement horizontal, erreur ou avertissement console au dernier contrôle.
Les captures de l'interface finale sont dans `captures-client/`.

Le lanceur Windows a été testé pour créer une base neuve puis conserver une base
existante. L'API et l'interface répondent sur les ports 8000 et 3000. L'arrêt des
serveurs par le script a également été vérifié.

## Limites

- La compilation et la validation annoncées portent sur le web. Les sources
  Android et iOS sont fournies, sans APK ni build iOS validé.
- Les tests API ne remplacent pas un contrôle manuel exhaustif de tous les écrans.
- Une exception clavier du moteur Flutter a été observée pendant une saisie
  automatisée ; le parcours métier a abouti et aucun masquage des exceptions
  n'a été ajouté.
- Messages et notifications utilisent une interrogation périodique de cinq
  secondes, sans notifications push externes.
- Aucun test de charge, audit d'intrusion ou déploiement de production n'est
  annoncé. L'audit Composer concerne les dépendances, pas toute l'application.
