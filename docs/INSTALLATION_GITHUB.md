# Installation depuis les sources

## Prérequis

- Git et Composer.
- PHP 8.2+ : PDO SQLite, SQLite3, mbstring, fileinfo, OpenSSL, cURL et ZIP.
- Flutter stable avec Dart 3.9 ou plus récent, inférieur à 4.

Les versions utilisées pour les vérifications figurent dans [VALIDATION.md](VALIDATION.md).

## Installer et initialiser

```powershell
git clone https://github.com/soukaina188/Containerization-Technologies-Project.git
cd Containerization-Technologies-Project
composer --working-dir=backend install
php scripts/setup.php
```

`setup.php` crée `.env` à partir de l'exemple, génère la clé locale, crée
`backend/database/database.sqlite`, applique les migrations et charge les exemples
si la base est neuve. Il conserve les données d'une base existante.

## Lancer l'API

Dans un terminal, depuis la racine du projet :

```powershell
cd backend
php artisan serve --host=127.0.0.1 --port=8000
```

## Lancer Flutter

Dans un autre terminal, depuis la racine du projet :

```powershell
cd mobile
flutter pub get
flutter run -d chrome --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

Pour l'émulateur Android, remplacer l'URL de l'API par
`http://10.0.2.2:8000/api`. Sur un appareil physique, utiliser une adresse serveur
accessible depuis son réseau et adapter les origines autorisées et HTTPS.

## Compiler la version web et utiliser les lanceurs Windows

Depuis la racine du projet :

```powershell
cd mobile
flutter build web --release --no-web-resources-cdn --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
cd ..
New-Item -ItemType Directory -Path web -Force | Out-Null
Copy-Item -Path mobile/build/web/* -Destination web -Recurse -Force
```

Arrêter les serveurs lancés manuellement, puis ouvrir `LANCER_TASK.cmd`.
PHP doit être accessible dans le PATH ou par la variable `TASK_PHP`.
Utiliser `ARRETER_TASK.cmd` pour terminer les serveurs démarrés par ce lanceur.

## Exécuter les tests

```powershell
cd backend
php artisan test
cd ../mobile
flutter analyze
flutter test
```

Le contrôle HTTP réel nécessite une API déjà démarrée et Python 3.11+ :

```powershell
python tools/verify_http.py
```

Ce contrôle crée trois comptes fictifs uniques et leurs missions de test. Les
comptes de présentation sont décrits dans le [README](../README.md).
