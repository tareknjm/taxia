# Grand Taxi intra-ville

Plateforme de réservation et de gestion des places partagées en grand taxi (PFA EMSI Rabat, 5IIR DDSI, 2026–2027).
Applications client et chauffeur (Flutter), API (NestJS), base PostgreSQL + PostGIS, back-office, simulateur et prévision.

- Stack : [docs/STACK.md](docs/STACK.md)
- Contrat temps réel : [docs/TEMPS_REEL.md](docs/TEMPS_REEL.md)
- Planning (14 semaines) : [docs/PLANNING.md](docs/PLANNING.md)

## Démarrage rapide

Prérequis : Docker Desktop lancé, Node 22+.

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

## Applications mobiles

L'API doit tourner. Dans deux terminaux, sans téléphone :

```powershell
cd apps/driver_app
flutter run -d chrome
```

```powershell
cd apps/client_app
flutter run -d chrome
```

Les comptes de test sont dans `ACCOUNTS`, en haut de `apps/api/scripts/seed.mjs`.

En mode debug, l'application chauffeur simule la conduite le long de la ligne. Pour utiliser le vrai GPS : `--dart-define=SIMULATE_DRIVING=false`.

Sur un téléphone Android relié au même réseau : `--dart-define=API_URL=http://<adresse du PC>:3100`.

## Structure

```
apps/api/            API NestJS
apps/client_app/     application client (Flutter)
apps/driver_app/     application chauffeur (Flutter)
packages/taxi_core/  code commun aux deux applications
packages/taxi_ui/    design system (thème, composants)
apps/design_gallery/ catalogue visuel du design system
apps/prototype/      maquettes cliquables (69 écrans, FR et AR)
db/migrations/       schéma SQL versionné (PostGIS)
infra/               docker-compose
docs/                stack, planning
```
