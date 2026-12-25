# Contrat temps réel (BF4)

Connexion Socket.IO à l'adresse de l'API, avec le jeton de session : `io(url, { auth: { token } })`.
Un refus arrive dans `connect_error` : `session_required` ou `session_expired`.
Un compte suspendu se connecte : il doit pouvoir terminer sa course ou sa réservation en cours.

Les messages vont du serveur vers l'application. Toutes les commandes passent par HTTP, avec un `commandId`.

| Événement | Destinataire | Contenu | Accusé |
|---|---|---|---|
| `sync` | chacun, à chaque connexion | Client : `booking`, `taxi`. Chauffeur : `ride`, `bookings`. Tous : `missed`, les notifications non reçues depuis 10 minutes | oui |
| `taxi` | client accepté, jusqu'à la montée | `lon`, `lat`, `measuredAt`, `ageSec`, `stale`, `seq`, `etaSec`, `plate`, `state`… | non |
| `notification` | l'intéressé | `event` (`booking.accepted`, `booking.arrived` quand le taxi est au point de montée…), `payload` avec `bookingId`, `state`, `version` | oui |

## Règles pour les applications

1. **Reconnexion** : remplacer tout l'état affiché par celui de `sync`.
2. **Ordre** : ignorer une `notification` dont la `version` est inférieure à celle déjà affichée, et un `taxi` dont le `seq` est inférieur ou égal au dernier reçu.
3. **Âge** : faire vieillir `ageSec` à l'écran ; au-delà de 20 s, marquer la position comme ancienne.
4. **Accusé** : appeler la fonction reçue avec `sync` et `notification`. Sans accusé sous 2 s, le message part aussi en push : l'application doit ignorer un `id` déjà traité.
5. **Chauffeur** : envoyer `POST /rides/:id/position` toutes les 5 s, en reprenant `seq` après le `lastSeq` de la course.

## Parcours d'un message

Le changement d'état et sa notification sont écrits dans la même transaction. PostgreSQL publie le message au
`COMMIT` (`NOTIFY`) et chaque instance de l'API le remet à ses utilisateurs connectés. Une panne de
l'envoi ne touche donc jamais la réservation (T11). Push : 5 tentatives, espacées de 5 s à 80 s.
