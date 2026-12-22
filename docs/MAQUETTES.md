# Maquettes (phase 4)

69 écrans cliquables : 43 côté client, 26 côté chauffeur, en français et en arabe, en clair et en sombre. Code : `apps/prototype`.

```powershell
cd apps/prototype
flutter run -d chrome
```

## Pourquoi du code et pas un fichier Figma

Je ne peux pas créer de fichier Figma. Les maquettes sont donc faites avec le vrai design system (`taxi_ui`) : ce que vous voyez est exactement ce que l'application affichera, et il n'y a rien à « traduire » entre maquette et code. Le prototype ne contient aucune logique : pas de réseau, pas de base de données, seulement des écrans et des liens entre eux.

Si votre école ou un jury attend un fichier Figma, les valeurs de [DESIGN_SYSTEM.md](DESIGN_SYSTEM.md) se saisissent telles quelles comme variables, et la planche (voir plus bas) sert de référence pour les redessiner.

## Ce qu'on peut faire

| Vue | À quoi elle sert |
|---|---|
| **Parcours** | Le téléphone au centre, la liste des écrans à gauche. On touche les boutons comme dans l'application. À droite, **Simuler un événement** : la réponse du chauffeur, le refus, l'absence de réponse, la coupure de réseau, le taxi qui arrive |
| **Planche** | Tous les écrans côte à côte, par étape. Pour relire, comparer, repérer les incohérences |
| Client / Chauffeur | Change de parcours |
| FR / عربي | Change la langue et le sens de lecture |
| Clair / Sombre | Change de thème |

Lien direct vers un écran, avec langue et thème : `…/#c.options?ar=1&dark=1`, `…/#d.request`. Les identifiants sont dans la colonne de droite (`c.` client, `d.` chauffeur).

## Les écrans

### Client (43)

| Étape | Écrans |
|---|---|
| Premiers pas (9) | Démarrage, langue, présentation, téléphone, code SMS, code faux, prénom, autorisation de la position, autorisation des notifications |
| Chercher un taxi (7) | Accueil, choix de l'arrivée, recherche en cours, taxis proposés, aucun taxi, nombre de places, récapitulatif |
| Le trajet (14) | Attente du chauffeur, annulation de la demande, refus, pas de réponse, demande annulée, demande acceptée, taxi qui approche, hors ligne, position ancienne, annulation du trajet, taxi arrivé, à bord, partage du trajet, alerte sécurité |
| Fin de trajet (3) | Arrivée, note, remerciement |
| Compte et aide (10) | Compte, historique, historique vide, détail d'un trajet, signalement, signalement envoyé, langue, réglages, suppression du compte, aide |

### Chauffeur (26)

| Étape | Écrans |
|---|---|
| Connexion et dossier (4) | Connexion, dossier à compléter, ajout d'un document, dossier en vérification |
| En service (9) | Accueil hors ligne, choix de la ligne, véhicule, en attente, réseau perdu, passage hors ligne, demande entrante, demande expirée, refus |
| Le trajet (9) | Vers le passager, réseau perdu en route, annulation, arrivé, passager absent, en course, alerte sécurité, course terminée, écart de prix |
| Gains et compte (4) | Gains, historique, profil, réglages |

## Choix de conception

- **Une seule action principale par écran**, en safran. Le reste est secondaire ou discret.
- **Le prix est connu avant de demander** (écran « nombre de places » puis récapitulatif) : c'est le point que les chauffeurs ne peuvent pas contourner, et celui qui rassure le plus.
- **Le chauffeur a 15 secondes** : l'anneau et le nombre de secondes sont affichés ensemble, l'état « demande expirée » existe pour ne pas laisser le chauffeur dans l'incertitude.
- **Chaque panne a son écran** : coupure réseau, position ancienne, refus, absence de réponse. Une application de transport se juge sur ces moments, pas sur le cas où tout va bien.
- **Pas de paiement dans l'application** : le règlement en espèces est rappelé aux moments clés (présentation, places, récapitulatif, arrivée), et le chauffeur peut signaler un écart de prix.
- **Sécurité à portée de pouce** : bouton bouclier pendant le trajet, partage du lien à des proches, appel de la police en premier.
- **Suppression du compte** dans les réglages, avec confirmation explicite : obligatoire pour les boutiques d'applications et pour la vie privée.
- **La carte est dessinée** (`mock_map.dart`) au style cible décrit dans le design system : fond sable ou nuit, ligne du taxi en trait épais, taxi en pastille safran. Elle montre l'intention sans dépendre d'un fournisseur de tuiles.

## Vérifications

`flutter test` dans `apps/prototype` : 141 tests.

- Chaque écran s'affiche sans débordement, en français clair et en arabe sombre, sur 390 × 844.
- Chaque bouton de chaque écran mène à un écran qui existe, et chaque événement simulé aussi.
- Les identifiants sont uniques.

Ce que les tests ont trouvé : des boutons sans surface Material sous le panneau du bas (retours tactiles absents), un compte à rebours qui plantait. Corrigés.

Vérifié à l'écran dans le navigateur : accueil, taxis proposés, attente, position ancienne, places en arabe, demande entrante, gains en arabe, dossier en sombre, code faux. Pas encore sur un vrai téléphone.

## Ce qui reste

- **Phase 5, tests d'usage** : montrer le prototype à 5 vrais passagers et 3 chauffeurs, leur donner une tâche (« demandez un taxi pour Hay Riad »), observer sans aider, noter où ils hésitent. C'est la seule étape qui ne peut pas être faite sans personnes. Le lien du prototype peut leur être envoyé une fois publié.
- **Relecture de l'arabe** par un locuteur natif : mes traductions sont en arabe standard simple, pas en darija ; à valider pour le ton.
- **Illustrations** des écrans vides et de la présentation : ici des icônes.
- **Animations** : transitions entre écrans, glissement du taxi sur la carte. À préciser quand le style sera validé.
- **Écrans non couverts** : paiement par carte (hors périmètre), chat avec le chauffeur, courses programmées, tableau de bord administrateur (back-office : dessiné ensuite avec le même design system, en pleine largeur, voir [BACKOFFICE.md](BACKOFFICE.md)).

## Mise à jour : charte du canevas actuel

Les maquettes suivent la nouvelle charte (voir `DESIGN_SYSTEM.md`) : tutoiement, montants en MAD, bandeaux « espèces », bouclier de sécurité, carte redessinée. Écrans refaits d'après le canevas conducteur : `d.to_pickup`, `d.on_trip`, `d.done`, `d.earnings`. Deux écrans de panne plein écran s'ajoutent (`c.outage`, `d.outage`), soit 71 écrans.
