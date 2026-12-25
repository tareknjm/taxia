# Trajets intra-ville

Un grand taxi de ville ne fait pas « un départ, une arrivée » : il tourne sur sa ligne, prend des gens dans la
rue et repart dans l'autre sens. Ces règles complètent le cahier des charges et restent à y intégrer.

## Passagers de la rue
- Le chauffeur compte avec **+** et **−** les passagers montés sans l'application.
- Leurs places ne sont plus proposées. La base refuse que réservées + à bord + rue dépassent la capacité.
- L'application envoie le nombre total, pas un écart : un renvoi après coupure ne compte pas deux fois.

## Client absent
- L'arrivée est constatée par le serveur : taxi à 100 m ou moins du point de montée, le long de la ligne. Le
  client est prévenu et voit le décompte.
- Après 2 minutes sur place, « Passager absent » devient possible. L'état final est `no_show`, les places sont rendues.
- Si le taxi s'éloigne de plus de 200 m, l'attente repart de zéro.

## Annulation par le chauffeur
- Possible après acceptation et avant la montée, avec un motif : panne, plus de place, autre raison.
- La réservation passe à `cancelled` avec ce motif, montré au client.

## Départ à la station
- Une montée est acceptée devant le taxi, ou jusqu'à 50 m derrière lui.

## Demi-tour
- « Repartir » clôt la course et ouvre celle du sens inverse, avec la même capacité, en une seule transaction.
- Refusé s'il reste un groupe en attente, engagé ou à bord.
- Le sens inverse est une ligne publiée de la même ville et du même nom, dont les deux bouts sont à moins de
  500 m de ceux de l'aller. Sans elle, le bouton n'apparaît pas.
- Le compteur de la rue repart à zéro, après confirmation.

## Réglages de l'API

| Variable | Défaut | Rôle |
|---|---|---|
| `BOARDING_TOLERANCE_M` | 50 | Montée acceptée derrière le taxi |
| `ARRIVAL_M` | 100 | Distance à laquelle le taxi est « arrivé » |
| `NO_SHOW_WAIT_S` | 120 | Attente avant de déclarer une absence |

Le message d'erreur de l'application cite « 2 minutes » : le modifier avec `NO_SHOW_WAIT_S`.

## Hors de ce lot
Prix, places comptées par tronçon, arrêt le plus proche proposé au client.
