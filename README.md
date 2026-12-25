# Grand Taxi intra-ville

[![CI](https://github.com/tareknjm/taxia/actions/workflows/ci.yml/badge.svg)](https://github.com/tareknjm/taxia/actions/workflows/ci.yml)

Plateforme de réservation et de gestion des places partagées en grand taxi (PFA EMSI Rabat, 5IIR DDSI, 2026–2027).
Une seule application Blasa (passager et chauffeur, Flutter), API (NestJS), base PostgreSQL + PostGIS, back-office, simulateur et prévision.

- Stack : [docs/STACK.md](docs/STACK.md)
- Contrat temps réel : [docs/TEMPS_REEL.md](docs/TEMPS_REEL.md)
- Règles des trajets en ville : [docs/TRAJETS.md](docs/TRAJETS.md)
- Planning (14 semaines) : [docs/PLANNING.md](docs/PLANNING.md)

## Lancer Blasa en une commande

Prérequis : Docker Desktop lancé (base `docker compose -f infra/docker-compose.yml up -d`), Node 22+, Flutter.

```powershell
.\scripts\blasa.ps1
```

Une seule adresse : **http://localhost:3100**. L'API sert l'application elle-même ; depuis un téléphone sur le même Wi-Fi, l'adresse du PC s'affiche au lancement. Le compte choisit l'espace : un passager réserve, un chauffeur conduit (choix « Je voyage » / « Je conduis » à l'inscription). Comptes de démo : `cliente@demo.test` / `demo-cliente`, `chauffeur@demo.test` / `demo-chauffeur`. Après une modification de l'application : `.\scripts\blasa.ps1 -Build`.

## Démarrage pour le développement

```powershell
docker compose -f infra/docker-compose.yml up -d
cd apps/api
npm install
npm run migrate
npm test        # base séparée « taxi_test », créée au premier lancement
npm run seed    # ligne, chauffeur approuvé et cliente de test
npm run dev
```

Créer le premier administrateur (l'inscription publique ne crée que des clients et des chauffeurs) :

```powershell
$env:ADMIN_EMAIL = "..."; $env:ADMIN_PASSWORD = "..."; npm run create-admin
```

En production, la variable `JWT_SECRET` est obligatoire.

L'API écoute sur `http://localhost:3100`, `GET /health` vérifie la base.

Voir BF1 à BF5 en action, chaque réponse à côté de l'exigence du cahier des charges : `npm run demo` (dans `apps/api`). BF6 (statistiques, simulateur à graine, prévision, créneaux conseillés) : [docs/BF6.md](docs/BF6.md).

## Application Blasa (développement)

```powershell
cd apps/blasa_app
flutter run -d chrome --dart-define=API_URL=http://localhost:3100
```

Les comptes de test sont dans `ACCOUNTS`, en haut de `apps/api/scripts/seed.mjs`. Un compte admin ou support ouvre le back-office, en pleine largeur : [docs/BACKOFFICE.md](docs/BACKOFFICE.md). En debug, l'espace chauffeur simule la conduite le long de la ligne ; vrai GPS : `--dart-define=SIMULATE_DRIVING=false`. Sur un téléphone Android : `--dart-define=API_URL=http://<adresse du PC>:3100` (émulateur : `10.0.2.2`).

## Intégration continue

À chaque push sur `main` et chaque pull request ([.github/workflows/ci.yml](.github/workflows/ci.yml)) : tests de l'API sur PostgreSQL + PostGIS, puis analyse et tests de chaque projet Flutter (sous Windows, comme les images de référence), et compilation web de l'app Blasa.

## Structure

```
apps/api/            API NestJS
apps/blasa_app/      application unique : lib/client (passager), lib/driver (chauffeur), lib/backoffice (admin, support)
packages/taxi_core/  modèles, client d'API, session, écrans communs
packages/taxi_ui/    design system (thème, composants)
apps/design_gallery/ catalogue visuel du design system
apps/prototype/      maquettes cliquables (69 écrans, FR et AR)
db/migrations/       schéma SQL versionné (PostGIS)
infra/               docker-compose
docs/                stack, planning
```
