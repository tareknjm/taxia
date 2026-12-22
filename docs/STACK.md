# Stack technique — Grand Taxi intra-ville

Choix arrêtés le 16 décembre 2026. Chaque choix est justifié par une exigence du CDC v1.0.

## Vue d'ensemble

```
 App Blasa (Flutter) ─┐                       ┌─ PostgreSQL 16 + PostGIS 3  (données, géo, verrous)
  passager, chauffeur ─┼─ HTTPS + WebSocket ─► API NestJS ─┤
  back-office (web)   ─┘                       └─ Service prévision (Python/FastAPI)  [BF6, optionnel]
 Simulateur (TS, graine) ──► API (mêmes endpoints que les apps)
```

| Couche | Choix | Pourquoi |
|---|---|---|
| Mobile (client + chauffeur) | **Flutter 3.47 / Dart 3.13** (`ChangeNotifier`, http, socket_io_client, flutter_map + OSM, geolocator ; firebase_messaging à venir) | Un seul langage pour 2 apps, partage d'un package `taxi_core` (modèles, client API). Carte OSM = pas de clé payante. Géolocalisation arrière-plan côté chauffeur. |
| API | **NestJS 11 (TypeScript) sur Fastify** | Modules par bloc BF1–BF6, guards de rôle (BF5-RG01), WebSocket Gateway intégré, validation Zod/class-validator. |
| Base de données | **PostgreSQL 16 + PostGIS 3** | Géométrie des lignes (`LineString`), corridor 200 m (`ST_DWithin` en `geography`), progression le long de la ligne (`ST_LineLocatePoint`) — le cœur de l'appariement BF2. Verrous de ligne et contraintes `CHECK` pour garantir zéro dépassement de capacité (BF3). |
| Accès données | **`pg` + SQL versionné** (`db/migrations`) | Le SQL spatial et les verrous `FOR UPDATE` doivent rester lisibles et testables ; un ORM masquerait ce qui compte. |
| Temps réel | **Socket.IO (WebSocket) + `LISTEN/NOTIFY` de PostgreSQL** | Positions < 3 s (95 %), reconnexion avec resynchronisation (BF4-RG02), droit de suivi relu en base à chaque diffusion (BF4-RG01). Le message part au `COMMIT`, donc jamais pour une décision annulée, et sans Redis à exploiter. |
| Expiration des demandes (30 s) | **Balayage SQL chaque seconde** dans l'API (`FOR UPDATE SKIP LOCKED`) | L'échéance vit en base : lecture et acceptation la vérifient elles-mêmes, donc un balayage en retard est sans danger (BF3-US04).  |
| Notifications | **Firebase Cloud Messaging** (stub local en dev) | T11 : la décision persiste même si le push tombe ; table `notifications` avec tentatives. |
| Itinéraire / ETA | **OSRM** (extrait Maroc, Docker) avec repli sur la distance le long de la ligne | ETA et détour des trajets croisés (BF2-US04, plafond 120 s). |
| Back-office | **Dans l'app Blasa (Flutter web), pleine largeur pour les comptes admin et support** + flutter_map | Tracer les lignes et arrêts (BF1-US04), dossiers, modération, statistiques, prévision. Décidé le 22 décembre 2026 à la place de Next.js : une seule application, un seul design system, un seul client d'API déjà testé. Voir [BACKOFFICE.md](BACKOFFICE.md). |
| Prévision (BF6) | **Python 3.13 + FastAPI + statsmodels / LightGBM** | Module complémentaire isolé : s'il tombe, la réservation continue (BF6-RG03). |
| Simulateur | **TypeScript (CLI) + PRNG à graine (mulberry32)** | Même graine = mêmes entrées (BF6-US02) ; chaque échec de CI porte sa graine. |
| Qualité | **Jest + Testcontainers** (API), **flutter_test** (back-office compris), **k6** (charge 50 × 20) | T01–T12 du CDC deviennent des tests automatisés. |
| Infra | **Docker Compose** (postgis, api qui sert aussi l'app web, forecast, osrm) + **GitHub Actions** | Exigence de reproductibilité du CDC. |
| Observabilité | Pino (logs JSON), `/health`, `/metrics` Prometheus, latence de remise des positions mesurée | Preuves de la recette (« 95 % < 3 s »). |

## Monorepo

```
grand-taxi/
├─ apps/
│  ├─ api/             NestJS
│  ├─ blasa_app/       Flutter, application unique (passager, chauffeur, back-office), servie par l'API sur le web
│  ├─ simulator/       TS CLI
│  └─ forecast/        FastAPI
├─ packages/taxi_core/ Dart partagé (modèles, client REST/WS)
├─ db/migrations/      SQL versionné
├─ infra/              docker-compose, OSRM, CI
└─ docs/
```

## Décisions techniques structurantes

1. **Capacité garantie par la base, pas seulement par le code.** `rides` porte `capacity_offered`, `committed_seats`, `onboard_seats` avec `CHECK (committed_seats + onboard_seats <= capacity_offered)`. L'acceptation est une fonction SQL atomique (`fn_booking_command`) : verrou de la course, relecture du solde, engagement ou refus « places indisponibles ». Deux acceptations concurrentes (T04) ne peuvent pas dépasser le solde, même avec un bug applicatif.
2. **Idempotence par commande.** Toute mutation porte un `command_id` (UUID client). La table `commands` renvoie le résultat enregistré au rejeu (BF3-RG03, T05, T08).
3. **Transitions d'état gardées.** Un `UPDATE … WHERE state = <attendu>` + colonne `version` : seule la première transition admissible gagne (T06 annulation vs montée).
4. **Positions ordonnées.** Chaque message GPS a un `seq` ; `UPDATE rides SET … WHERE last_seq < $seq` ignore les mesures anciennes (T07). Position périmée > 20 s ⇒ course exclue de la recherche.
5. **Appariement en SQL spatial** : progression = `ST_LineLocatePoint(ligne, point projeté)` ; éligible si prise en charge devant le taxi, dépose après la prise en charge, corridor ≤ 200 m, groupe ≤ places libres — filtres appliqués *avant* tout classement (BF2-RG03).
6. **Données du simulateur isolées** (`is_simulated`) — jamais mêlées aux statistiques réelles (BF6-RG02).
7. **Paiement hors périmètre** : espèces à bord, aucune table financière.
