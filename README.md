# Grand Taxi intra-ville

Plateforme de réservation et de gestion des places partagées en grand taxi (PFA EMSI Rabat, 5IIR DDSI, 2026–2027).
Applications client et chauffeur (Flutter), API (NestJS), base PostgreSQL + PostGIS, back-office, simulateur et prévision.

- Stack : [docs/STACK.md](docs/STACK.md)
- Planning (14 semaines) : [docs/PLANNING.md](docs/PLANNING.md)

## Démarrage rapide

Prérequis : Docker Desktop lancé, Node 22+.

```powershell
docker compose -f infra/docker-compose.yml up -d
cd apps/api
npm install
npm run migrate
npm test
npm run dev
```

Créer le premier administrateur (l'inscription publique ne crée que des clients et des chauffeurs) :

```powershell
$env:ADMIN_EMAIL = "..."; $env:ADMIN_PASSWORD = "..."; npm run create-admin
```

En production, la variable `JWT_SECRET` est obligatoire.

L'API écoute sur `http://localhost:3000`, `GET /health` vérifie la base.

## Structure

```
apps/api/       API NestJS
db/migrations/  schéma SQL versionné (PostGIS)
infra/          docker-compose
docs/           stack, planning
```
