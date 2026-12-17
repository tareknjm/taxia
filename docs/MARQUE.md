# Nom et identité : phase 2 de la refonte

## Ce qu'un bon nom doit faire ici

1. Se prononcer pareil en français et en arabe, sans hésitation.
2. S'écrire en arabe avec des lettres qui dessinent bien (le logotype arabe est dessiné, pas tapé).
3. Dire le produit : **une place dans un taxi qui suit une ligne**.
4. Être court (2 à 3 syllabes), facile à dire à un chauffeur.
5. Être libre : domaine, compte Play Store, réseaux sociaux, marque à l'OMPIC.

## Présélection

| Nom | Arabe | Sens | Pour | Contre |
|---|---|---|---|---|
| **Blasa** | بلاصة | « la place » en darija, la place dans la voiture | Dit exactement le produit ; tout le monde le comprend et l'utilise tous les jours ; court ; le « ب » se dessine très bien | Mot courant : demande une vérification de marque sérieuse ; probablement pris comme nom de lieu ou de petite entreprise |
| **Khatt** | خط | « la ligne » (de taxi, de bus) | Reflète le modèle par lignes ; très court | Moins chaleureux ; se confond avec « écrire, calligraphie » |
| **Rkab** | ركب | « monte » (impératif) | Verbe d'action, comme « Allez » | Difficile à lire pour un francophone (« rkab » sans voyelle) |
| **Taxia** | تاكسيا | taxi + suffixe | Déjà le nom du dépôt ; facile à lire | Le « ia » évoque l'intelligence artificielle, pas la place ; générique |

**Recommandation : Blasa.** C'est le seul nom qui porte la différence avec Uber et inDrive : on ne réserve pas une voiture, on réserve **une place**. Le slogan s'écrit tout seul : « Ta blasa, sur la ligne. » En français : « Votre place dans le grand taxi. »

## À vérifier avant de s'engager (à faire par vous)

- OMPIC : recherche d'antériorité sur « Blasa » dans les classes 9, 39 et 42 (logiciels, transport, services numériques).
- Google Play : le nom exact n'est pas déjà pris par une app de transport.
- Noms de domaine : blasa.ma, blasa.app, getblasa.com.
- Réseaux : Instagram, Facebook, TikTok.

Si « Blasa » est déjà pris dans le transport, la suite de la liste est : Khatt, puis une variante (Blasa Go, Blassa).

## Pistes de logo

Trois directions sont dessinées dans [docs/brand/exploration.html](brand/exploration.html), pour le nom Blasa. Elles sont à ouvrir dans un navigateur ; chacune est montrée sur fond clair, sur fond de marque, en 16 px, en icône d'application et avec le nom en latin et en arabe.

- **A. Ligne** : la lettre arabe « ب » est aussi une ligne avec un arrêt. Un seul signe pour le nom et pour le produit.
- **B. Arrêts** : trois arrêts sur une diagonale, le dernier plus gros. C'est la forme réelle de la première ligne (Agdal → Hay Riad).
- **C. Siège** : un siège vu de profil et un passager. Le plus littéral, le plus lisible à 16 px.

Les tracés sont des esquisses. Le logotype final (latin et arabe) sera redessiné à la main, pour que les deux écritures aient le même poids.

## Couleurs d'essai

| Rôle | Valeur | Remarque |
|---|---|---|
| Nuit | `#15131D` | Sérieux et rassurant ; ni le noir d'Uber, ni le vert d'inDrive |
| Safran | `#FFB020` | L'arrêt, le passager, l'action : un seul point d'accent par écran |
| Sable | `#F6F1E7` | Fond clair chaud, moins froid que le blanc pur |

## Décision : piste A, « la ligne »

Le symbole retenu est la lettre arabe « ب » lue comme une ligne avec un arrêt. Le nom **Blasa** est le nom de travail ; il devient définitif après la vérification OMPIC.

### Fichiers

Tout est dans `docs/brand/logo/`. Pour les régénérer : `python docs/brand/generer-logo.py`.

| Fichier | Usage |
|---|---|
| `symbole.svg`, `symbole-blanc.svg`, `symbole-mono.svg`, `symbole-mono-blanc.svg` | Symbole seul, en couleur, sur fond sombre, en une couleur |
| `logo.svg`, `logo-blanc.svg`, `logo-mono.svg`, `logo-mono-blanc.svg` | Symbole + logotype « blasa » |
| `icone-fond.svg`, `icone-premier-plan.svg`, `icone-monochrome.svg` | Icône Android adaptative (108 sur 108, zone sûre de 66) |
| `icone.svg` | Icône carrée pour la fiche Google Play |

La planche [identite.html](brand/identite.html) montre le kit avec ses règles : variantes, zone de protection, taille minimale, couleurs, interdits.

### Règles retenues

- Un seul trait de 8 unités pour le symbole et pour les lettres, un seul point d'accent.
- Le point du symbole repose sur la ligne de base des lettres.
- Taille minimale : symbole 16 px, logo 80 px de large.
- Safran `#FFB020` : jamais pour du texte sur fond clair (contraste 1,6:1). Il sert au point, à l'action principale et aux états actifs.
- Nuit `#15131D` sur sable `#F6F1E7` : 16,3:1. Blanc sur nuit : 18,4:1. Safran sur nuit : 10,0:1.

### Reste à faire

- **Logotype arabe** : « بلاصة » n'est pas encore dessiné. Il faut le tracer sur le même principe (trait de 8, extrémités rondes), idéalement avec un typographe arabe, ou partir d'une police libre (IBM Plex Sans Arabic ou Noto Sans Arabic, licence OFL) convertie en tracés. Cette police servira aussi dans l'application.
- **Police latine de l'interface** : à choisir en phase 3 ; elle doit s'accorder avec le trait monoligne et arrondi du logotype.
- **Intégration** : icône Android et favicon des deux apps, écran de lancement (phase 6, avec `flutter_launcher_icons`).
- **Si le nom change** : le symbole reste valable, seul le logotype latin est à redessiner.
