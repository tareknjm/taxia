# Back-office

Le back-office est dans l'application Blasa, à la même adresse (`http://localhost:3100` avec `.\scripts\blasa.ps1`).
Le compte décide de l'espace : un compte **admin** ou **support** ouvre le back-office, en pleine largeur, sans le cadre téléphone.
Il est pensé pour un ordinateur ; tout est en français et en arabe, clair et sombre, comme le reste de l'application.

Comptes de démonstration (`npm run seed`) : `admin@demo.test` / `demo-admin`, `support@demo.test` / `demo-support`.

## Administration

| Rubrique | Ce qu'on y fait | API | Exigence |
|---|---|---|---|
| **Dossiers** | File des dossiers à examiner (et approuvés, refusés, brouillons). Pièces présentes ou manquantes, véhicule, historique. **Approuver** (avec confirmation) ou **Refuser** avec un motif d'au moins 5 caractères, montré au chauffeur. | `GET /dossiers?state=`, `POST /dossiers/:id/decision` | BF1 |
| **Lignes** | Lignes de la ville, brouillons compris, avec version, longueur et arrêts ; tracé sur la carte. **Publier** un brouillon (il remplace la version publiée du même sens). **Créer le sens inverse** (le sens retourné est proposé). **Nouvelle ligne** : clics sur la carte dans le sens de circulation, puis choix des points qui sont des arrêts, noms en français et en arabe. Enregistrée en brouillon. | `GET /cities/:id/lines`, `POST /lines`, `POST /lines/:id/reverse`, `POST /lines/:id/publish` | BF1-US04, BF2 |
| **Demande** | Sur 7 ou 28 jours : demandes, passagers demandés, places acceptées (et leur part de la demande), passagers transportés ; passagers par heure ; détail par ligne, jour et heure. Source **réel**, **simulé** ou **tout** : le simulé est signalé en clair. | `GET /stats/demand` | BF6-US01, RG01, RG02 |
| **Prévision** | Observé (24 h passées) et prévu (24 h à venir), par heure et par ligne. **Calculer** lance le modèle ; les lignes sans historique suffisant sont nommées, avec leur nombre de demandes et le minimum requis. L'origine des données (réelles, simulées) est affichée. | `POST /forecasts/compute`, `GET /forecasts` | BF6-US03 |

## Support

| Rubrique | Ce qu'on y fait | API | Exigence |
|---|---|---|---|
| **Signalements** | Nouveaux, en cours, clos. Le détail montre le motif, le trajet, le client et le chauffeur (état du compte, plaque), la chronologie de la réservation et le suivi du support. **Prendre en charge**, puis **Ajouter une note**, **Suspendre** le client ou le chauffeur (motif obligatoire), **Réactiver** un compte suspendu, **Clore avec une décision** (envoyée au client). Seul l'agent qui a pris le signalement peut agir dessus. | `GET /reports`, `GET /reports/:id`, `POST /reports/:id/take`, `/notes`, `/suspend`, `/close`, `POST /accounts/:id/reinstate` | BF5 |

Les droits sont vérifiés par l'API (test `security.test.mjs`) : le menu ne fait que montrer ce que le rôle peut faire.

## Tests

`apps/blasa_app/test/app_test.dart` (pleine largeur, approbation, refus avec motif, parcours du support),
`test/backoffice/lines_test.dart` (tracé sur la carte, arrêts, sens inverse, publication),
`test/backoffice/stats_test.dart` (source réel/simulé, calcul de prévision, lignes sans historique).

## Limites

- Les pièces du dossier sont des références saisies par le chauffeur, pas encore des photos.
- L'éditeur crée une nouvelle ligne ; modifier une ligne existante point par point n'est pas encore possible (créer une nouvelle version en la retraçant).
- Pas de création de ville depuis l'écran (l'API `POST /cities` existe).
