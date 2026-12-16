# Planning détaillé — 14 semaines

Hypothèse : **S1 = semaine du lundi 14 décembre 2026**, S14 se termine le dimanche 21 mars 2027.
Si le calendrier officiel EMSI diffère, décaler les dates ; les durées et l'ordre restent valables.
Les jalons (colonne de droite) sont ceux du CDC §08.

| Sem. | Dates | Travail | Jalon |
|---|---|---|---|
| S1 | 14 → 20 déc | Mise en place du dépôt, Docker (PostGIS, Redis), schéma SQL initial, CI. Préparer le guide d'entretien terrain. | |
| S2 | 21 → 27 déc | Entretiens chauffeurs/usagers, relevé GPS de 2–3 lignes à Rabat (sens, arrêts, points de montée/dépose). Fiches datées. Valider seuils (30 s, 200 m, 120 s). | **CDC soumis à validation** |
| S3 | 28 déc → 3 jan | UML (cas d'usage, séquences réservation/montée/dépose, états de réservation), modèle de données, tracé des lignes en GeoJSON. | |
| S4 | 4 → 10 jan | Maquettes Figma : app client, app chauffeur (gestes larges, alerte sonore), back-office. Revue avec 2–3 chauffeurs. | **Dossier de conception** |
| S5 | 11 → 17 jan | **BF1** : auth JWT + rôles, dossiers chauffeur/véhicule, validation admin, lignes et arrêts ordonnés (import GeoJSON), journal d'audit. | |
| S6 | 18 → 24 jan | **BF2 + BF3** : ouverture de course, recherche spatiale (corridor, sens, solde), demande, acceptation atomique, annulation, expiration. Tests T02–T06. | |
| S7 | 25 → 31 jan | **BF4 (serveur)** : WebSocket, positions ordonnées/périmées, approche, montée, dépose, notifications ; **simulateur v0** (flotte + graine). Tests T07, T08, T11. | **Démonstration API** |
| S8 | 1 → 7 fév | App chauffeur : connexion, dossier, ouverture de course, GPS arrière-plan, fiche de demande accept/refus. | |
| S9 | 8 → 14 fév | App client : carte, saisie trajet, liste de taxis comparés, demande, suivi en direct, reconnexion. | |
| S10 | 15 → 21 fév | Back-office : lignes (éditeur carte), dossiers, modération BF5, historique, avis. Intégration des 3 clients. | **Parcours de bout en bout** (T12) |
| S11 | 22 → 28 fév | Trajets croisés (détour ≤ 120 s via OSRM), agrégats de demande BF6, statistiques, créneaux conseillés. | |
| S12 | 1 → 7 mars | Module prévision (FastAPI) sur données simulées, repli « Prévision indisponible » ; essais de charge k6 (50 clients × 20 passes, zéro dépassement) ; mesure latence positions. | **Version intégrée** |
| S13 | 8 → 14 mars | Corrections, durcissement sécurité (accès par rôle/appartenance), tests T01–T12 rejoués en CI, README + instructions Docker. | |
| S14 | 15 → 21 mars | Rapport, démonstration (parcours nominal + course concurrente rejouable), soutenance blanche. | **Rapport et démonstration** |

## Découpage par épopée (ordre de construction)

1. **Socle** (S1) — dépôt, schéma, Docker, CI. ← *commencé*
2. **BF1** Comptes / agréments / lignes
3. **BF2** Mise en ligne et appariement
4. **BF3** Réservation et places (cœur critique)
5. **BF4** Suivi, montée, dépose (temps réel)
6. **BF5** Historique, avis, modération
7. **BF6** Statistiques, simulateur, prévision

## Risques et parades

| Risque | Parade |
|---|---|
| Lignes non relevées à temps | Tracer 2 lignes minimum depuis OSM en secours, relevé terrain en complément. |
| GPS/batterie chauffeur | Intervalle 5 s configurable, mesure dès S8. |
| Concurrence sur les places | Contrainte `CHECK` en base + test de charge dès S7 (pas en fin de projet). |
| Module IA chronophage | Isolé, optionnel ; baseline statistique (moyenne par créneau) avant tout modèle. |
| Deux apps mobiles = double travail | Package Dart partagé `taxi_core`; design system commun. |

## Définition de « terminé » par bloc

Un bloc est terminé quand ses règles `BFx-RGxx` ont un test automatisé, que les tests `T0x` associés passent en CI, et qu'une démonstration manuelle est possible via Docker Compose.
