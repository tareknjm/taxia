# Déploiement, sauvegarde et sécurité

## Lancer en démonstration (un PC)
`.\scripts\blasa.ps1` — voir le README. Une adresse : `http://localhost:3100`.

## Mise en production (un serveur avec Docker)
1. Construire l'application : `cd apps/blasa_app && flutter build web`.
2. `copy infra\.env.example infra\.env`, puis remplir `DB_PASSWORD` et `JWT_SECRET` (32 caractères aléatoires minimum).
3. `docker compose -f infra/docker-compose.prod.yml --env-file infra/.env up -d --build`.
4. Créer le premier administrateur : `docker compose -f infra/docker-compose.prod.yml exec -e ADMIN_EMAIL=... -e ADMIN_PASSWORD=... api node scripts/create-admin.mjs`.
5. Placer un proxy HTTPS devant le port publié (Caddy ou nginx). Le GPS du navigateur et les notifications exigent HTTPS.

L'API **refuse de démarrer** en production si `JWT_SECRET` est court ou de démonstration, si `DATABASE_URL` porte un mot de passe de démonstration, ou si `CORS_ORIGINS` contient `*`. Les migrations passent avant chaque démarrage ; si l'une échoue, l'API ne démarre pas.

> Cette chaîne (Dockerfile, compose de production) est écrite mais **n'a pas été construite** : elle télécharge des images de base. À essayer une fois sur la machine cible.

## Sauvegarde et restauration
- Sauvegarde : `.\scripts\backup-db.ps1` → `backups\blasa-AAAAMMJJ-HHMMSS.dump` (14 dernières conservées, `-Keep` pour changer). À planifier chaque nuit (Planificateur de tâches Windows ou `cron`).
- Restauration : `.\scripts\restore-db.ps1 -File backups\blasa-….dump` → crée la base `taxi_restore`. Le script **refuse** de restaurer par-dessus `taxi` : on vérifie d'abord, puis on bascule.
- Vérifié : sauvegarde de la base de développement (215 comptes) restaurée dans une base neuve, 215 comptes retrouvés.
- Le dossier `backups/` n'est pas commité (il contient des données personnelles). Une sauvegarde qui reste sur la même machine que la base ne protège pas d'une perte de la machine : en copier une régulièrement ailleurs.

## Sécurité en place
- Toute route exige une session, sauf `GET /health`, `POST /auth/login` et `POST /auth/register`. Un test parcourt **toutes** les routes : sans jeton → 401 ; avec un rôle non autorisé → 403.
- Connexion : après 5 échecs sur un compte depuis une adresse, blocage 15 min (réponse 429 avec le délai) ; 30 échecs par adresse ; 20 inscriptions par adresse et par heure. Réglable : `LOGIN_MAX_FAILURES`, `LOGIN_MAX_FAILURES_PER_IP`, `LOGIN_WINDOW_S`, `REGISTER_LIMIT_PER_HOUR`.
- Les compteurs sont en mémoire : valables pour une instance. Avec plusieurs instances, les partager (Redis).
- Mots de passe hachés, sans révéler si l'adresse existe (temps de réponse identique).
- En-têtes : `nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin-when-cross-origin` (l'origine seule, exigée par les tuiles OpenStreetMap), géolocalisation limitée à l'origine. Pas de CSP stricte (Flutter web charge du WebAssembly).
- Rôles `admin` et `support` : jamais créés par l'inscription publique.
- Suspension : appliquée à chaque requête, sans attendre l'expiration de la session.

## Reste à faire côté sécurité
- Audit externe, rotation des secrets, journalisation centralisée.
- Compteurs de tentatives partagés si plusieurs instances.

## Carte
Les tuiles OpenStreetMap sont recolorées dans l'application (sable et encre le jour, nuit la nuit) : voir `blasaTileFilter` et le rendu de référence `packages/taxi_core/test/goldens/tuiles_blasa.png`. Ce n'est pas un style vectoriel : un vrai style maison (MapLibre / Protomaps) reste possible plus tard. L'usage intensif des tuiles publiques d'OpenStreetMap est limité par sa politique : prévoir un fournisseur de tuiles dédié en production.
