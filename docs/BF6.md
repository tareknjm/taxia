# BF6 — Pilotage, simulation et prévision

Tout ce bloc est **complémentaire** : si la prévision tombe, la réservation, le suivi et les décisions continuent (BF6-RG03, testé en renommant la table des prévisions).

## Comptage de la demande (BF6-RG01)
Chaque demande logique écrit **une** ligne dans `demand_events`, clé `commandId`. Une retransmission renvoie le résultat déjà enregistré avant toute insertion : trois demandes de 1, 2 et 3 places, la dernière envoyée deux fois, donnent 3 demandes et 6 passagers demandés (test T10).

## Isolation du simulé (BF6-RG02)
`users.is_simulated`, `rides.is_simulated`, `demand_events.is_simulated`. Un client simulé ne voit et ne réserve que des courses simulées, et inversement (409 sinon). Les statistiques ont un filtre `source` (`real` par défaut, `simulated`, `all`). Les comptes simulés n'entrent pas dans la file des notifications push. Trois grandeurs restent distinctes : **demandes exprimées**, **places acceptées**, **passagers transportés**.

## Statistiques (BF6-US01) — `GET /stats/demand` (admin)
Filtres : `cityId`, `lineId`, `from`, `to`, `source`. Lignes par ligne, date et heure (Africa/Casablanca) : `requests`, `passengersRequested`, `seatsAccepted`, `passengersTransported`. Une demande de 3 places = 1 réservation + 3 passagers demandés.

## Simulateur (BF6-US02) — admin
| Route | Rôle |
|---|---|
| `POST /simulations` | `{lineId, seed, scenario, drivers, capacity, clients, retransmitRate?, positionLossRate?, historyDays?}` |
| `GET /simulations`, `GET /simulations/:id` | liste, détail (série d'événements complète, flotte, résultats) |
| `POST /simulations/:id/replay` | rejoue les mêmes paramètres, vérifie `sameEvents` |

La série d'entrées est une **fonction pure** de la graine et des paramètres (mulberry32) ; son empreinte SHA-256 est rangée avec la simulation. Une défaillance se rattache donc à sa graine et se rejoue. Scénarios : `nominal`, `concurrent` (rafale de demandes simultanées sur un taxi), `network_loss` (retransmissions et positions perdues). Résultat : demandes, passagers, places acceptées, transportés, refus, **violations de capacité (doit rester 0)**, latences p50/p95.
Test de charge : 50 clients concurrents sur 6 places, zéro dépassement (la contrainte `ride_capacity_never_exceeded` de la base le garantit aussi).

CLI : `npm run simulate -- --seed 42 --scenario concurrent --clients 50 --drivers 1 --capacity 6`.
Données de démonstration : `--history 28` date les demandes simulées sur 28 jours, pointes à 7–9 h et 17–19 h.

## Prévision (BF6-US03) — admin
Modèle de base `baseline-dow-hour-v1` : moyenne des passagers demandés par ligne, jour de la semaine et heure sur les 4 dernières semaines. Pas de ligne prévue sous `FORECAST_MIN_EVENTS` (20) demandes : elle est signalée `not_enough_data`, rien n'est inventé.
- `POST /forecasts/compute {lineId?, horizonHours, source}` calcule et range dans `forecasts`.
- `GET /forecasts` : tableau où chaque ligne porte `observed` (demandes passées) et/ou `forecast` (estimation), plus `origin` (`real`, `simulated`, `mixed`) : une prévision issue de la démonstration le dit.

## Créneaux conseillés (BF6-US04) — chauffeur
`GET /hotspots` : jusqu'à 5 créneaux des 4 prochaines heures, les plus chargés d'abord. `{available:false}` si aucune prévision récente (`FORECAST_MAX_AGE_H`, 36 h) ou en cas de panne. L'app chauffeur affiche la carte « Créneaux conseillés » (FR/AR) ou le bandeau « Prévision indisponible » ; toucher une ligne la présélectionne.

## Évolutions prévues
Modèle Python/FastAPI (S12) derrière la même table `forecasts` ; tests k6 sur un environnement dédié ; tableau de bord web.
