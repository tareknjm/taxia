# Design system Blasa (phase 3)

Code : `packages/taxi_ui`. Catalogue visuel : `apps/design_gallery` (`flutter run -d chrome`, bascules clair/sombre et français/arabe). Identité : [MARQUE.md](MARQUE.md).

Principe : une seule source de vérité. Les écrans n'écrivent jamais une couleur, une taille ou une durée en dur : ils lisent les jetons et les composants.

## Décisions

| Sujet | Choix | Pourquoi |
|---|---|---|
| Police latine | Plus Jakarta Sans | Géométrique et arrondie, comme le trait du logo ; chiffres nets à petite taille |
| Police arabe | IBM Plex Sans Arabic | Sobre, bien lisible à 14 px, licence libre ; prend le relais automatiquement si le texte est arabe |
| Action principale | Safran avec texte nuit (8,2:1) | Le bouton le plus important de l'écran est aussi le plus visible, et il ne ressemble ni à Uber (noir) ni à inDrive (vert) |
| Rayons | 8 / 12 / 16 / 24 | Coins francs mais doux : boutons 16, cartes 24 |
| Grille | Multiples de 4 | |
| Mode sombre | Conçu avec le clair | Chaque couleur a sa valeur sombre ; le safran ne change pas |

## Jetons

### Couleurs sémantiques (`BlasaColors`)

| Rôle | Clair | Sombre |
|---|---|---|
| `background` | `#F6F3EC` | `#0A1B2E` |
| `surface` | `#FFFFFF` | `#112840` |
| `raised` | `#EFEADF` | `#1A3550` |
| `border` | `#DDD6C6` | `#2A4766` |
| `text` | `#0E2A47` | `#F3F6F9` |
| `muted` | `#56667A` | `#A9B7C6` |
| `accent` / `onAccent` | `#FFB400` / `#0E2A47` | idem |
| `brand` / `onBrand` | `#0E2A47` / blanc | `#1F3F63` / blanc |
| `success` | `#13794A` | `#4CC38A` |
| `warning` | `#8A5200` | `#FFC24D` |
| `danger` | `#B3261E` | `#FF8A7D` |
| `info` | `#1D5FA8` | `#7DB4F0` |

Chaque état a aussi un fond teinté (`successBg`, `warningBg`, `dangerBg`, `infoBg`).

**Contrastes (vérifiés par des tests)** : tout texte atteint 4,5:1 (norme WCAG AA) en clair comme en sombre, et les icônes d'état 3:1 sur leur fond teinté. Voir `test/colors_test.dart`.

**Deux exceptions connues**
- Le safran n'a que 1,6:1 sur fond clair : il ne porte jamais de texte seul ni d'information seule. Il est soit un fond de bouton (texte nuit), soit le point de la marque, soit entouré d'un contour nuit (point d'arrivée du trajet).
- En sombre, le bouton secondaire (`brand`) se distingue peu du fond : il porte une bordure et son libellé fait 10,8:1.

### Typographie

| Style | Taille / interligne | Graisse | Usage |
|---|---|---|---|
| `displayMedium` | 34 / 40 | 800 | Grand titre d'accueil |
| `headlineSmall` | 26 / 32 | 800 | Nombre de passagers, compte à rebours |
| `titleLarge` | 22 / 28 | 700 | Titre d'écran, heure d'arrivée |
| `titleMedium` | 18 / 24 | 700 | Départ et arrivée |
| `bodyLarge` | 16 / 24 | 400 | Texte courant |
| `bodyMedium` | 14 / 20 | 400 | Texte secondaire |
| `labelLarge` | 16 / 20 | 700 | Boutons |
| `labelMedium` | 14 / 18 | 600 | Étiquettes, libellés de champ |
| `bodySmall` | 12 / 16 | 400 | Aide, légendes (couleur atténuée) |

En arabe : interligne multiplié par 1,15 et pas d'espacement de lettres (il casserait les liaisons). Le texte reste lisible jusqu'à 200 % (testé).

### Autres jetons

- **Espacements** : 4, 8, 12, 16, 24, 32, 48 (`BlasaSpace`).
- **Cibles tactiles** : 48 minimum, 56 pour les boutons (`BlasaTouch`).
- **Mouvement** : 120 ms (retour tactile), 220 ms (changement d'état), 360 ms (transition d'écran), courbe `easeOutCubic` (`BlasaMotion`). Si la personne a réduit les animations dans son téléphone, toutes les durées passent à zéro et les squelettes s'immobilisent.

## Composants

| Composant | Rôle | Règles |
|---|---|---|
| `BlasaButton` | Primaire, secondaire, discret, danger | Une seule action primaire par écran. Pendant l'exécution : indicateur et appuis ignorés. Désactivé si `onPressed` est nul |
| `BlasaIconButton` | Bouton rond à icône | `tooltip` obligatoire (nom pour les lecteurs d'écran) |
| `BlasaField` | Champ de saisie | Libellé toujours au-dessus ; erreur avec icône, jamais la couleur seule ; focus en contour épais sombre |
| `SeatStepper` | Nombre de passagers | Nombre en grand, un point par place, bornes 1 à 6 |
| `RatingStars` | Note à saisir | Cinq cibles de 48, annoncée « 3 sur 5 » |
| `RatingBadge` | Note affichée | « Nouveau » si pas de note : un chauffeur sans avis n'est pas mal noté |
| `TaxiOptionCard` | Un taxi proposé | Heure d'arrivée en titre, sens du trajet et places en étiquettes, un seul bouton |
| `TripRoute` | Départ → arrivée | Une ligne et ses deux arrêts : le motif du logo |
| `PlateTag` | Plaque | Toujours de gauche à droite, même en arabe |
| `StatusBanner` | Hors ligne, retard, succès | Icône + texte ; annoncé automatiquement ; l'action passe sous le message |
| `StateChip` | Étiquette | Un point coloré double la couleur |
| `Skeleton`, `EmptyState` | Chargement, écran vide | L'écran vide dit pourquoi et propose la suite |
| `CountdownRing` | Délai d'une demande | Anneau + secondes en clair ; avance en continu |
| `BlasaSheet` | Panneau du bas | Poignée, coins de 24 |
| `BlasaMark` | Symbole | Même tracé que le SVG |

Tous les textes arrivent déjà écrits et accordés par l'appelant : le design system ne contient aucune phrase.

## Règles de mise en page

- **Droite à gauche** : marges en `EdgeInsetsDirectional`, alignements en `AlignmentDirectional`, jamais « gauche » ou « droite ». Les icônes directionnelles se retournent ; les plaques, numéros et e-mails restent de gauche à droite.
- **Texte long** : tout composant doit tenir sur 320 px avec le texte à 200 % (testé en clair, sombre, gauche-droite et droite-gauche). Ce test a déjà détecté un débordement du bandeau, corrigé.
- **Un point d'accent par écran** : le safran désigne l'action ou le but, pas la décoration.
- **L'état ne se lit jamais par la couleur seule** : toujours icône, mot ou forme en plus.

## Style de carte (spécification, pas encore appliquée)

La carte actuelle est le fond OpenStreetMap standard : chargé et daté. Le style cible, à appliquer sur une carte vectorielle :

- Fond sable (`#F6F3EC`) en clair, nuit profonde (`#0A1B2E`) en sombre.
- Routes en tons neutres, sans texte inutile ; seuls les grands axes et les quartiers sont nommés.
- **La ligne du taxi** en trait nuit de 6 px avec liseré blanc ; ses arrêts en points blancs à contour nuit.
- Taxi : pastille safran, qui glisse d'une position à l'autre au lieu de sauter.
- Départ : point creux ; arrivée : point safran à contour nuit (comme `TripRoute`).
- Attribution OpenStreetMap conservée.

À décider avec vous : le fournisseur de tuiles vectorielles (MapTiler, Stadia, ou tuiles Protomaps hébergées soi-même). Cela suppose un compte ou un hébergement, donc un coût à vérifier.

## Qualité

- 50 tests (`flutter test` dans `packages/taxi_ui`) : contrastes de toute la palette, cibles de 48, appui double ignoré, bornes du sélecteur, composants à 320 px avec texte à 200 % en quatre configurations, animations réduites.
- Le catalogue sert de contrôle visuel : chaque composant y est montré dans les quatre configurations.

## Ce qui n'est pas fait

- **Maquettes Figma** : à construire à partir de ces jetons (les valeurs ci-dessus peuvent être saisies telles quelles comme variables Figma). Je ne peux pas créer le fichier moi-même.
- **Carte vectorielle** : voir plus haut.
- **Polices embarquées** : le thème charge les polices au premier affichage (Google Fonts). Pour la version publiée, elles doivent être incluses dans l'application (hors ligne, et pas d'appel réseau vers un tiers) : prévu en phase 6.
- **Logotype arabe** : voir [MARQUE.md](MARQUE.md).
- **Illustrations** des écrans vides et de l'accueil.
- **Retour sonore et vibration** des demandes entrantes (chauffeur) : existant dans l'app actuelle, à reprendre en phase 6.
- **Intégration** dans les deux applications : phase 6.

## Refonte : charte du canevas actuel

Le design system applique désormais la charte du canevas actuel (palette sable / nuit, safran `#FFB020`, violet `#5B2EFF`).

- **Typographie** : Bricolage Grotesque 800 (titres, montants) et Inter ; en arabe, Noto Kufi Arabic (titres) et IBM Plex Sans Arabic (texte). Les polices sont embarquées dans `taxi_ui` (voir « Polices embarquées » plus bas).
- **Hauteurs** : bouton principal 58, Accepter 64, Passer en ligne 72, secondaire 52, ghost 44, bouclier 60 ; rien sous 44 px. Marges d'écran de 20 px.
- **Rayons** : panneau bas 32, grandes cartes 24-28, cartes 20, bouton principal 18, secondaire 16.
- **Nouveaux composants** : `Avatar`, `HeroAmount`, `CashBanner`, `ShieldButton`, `SectionLabel`, `DarkBanner`, `OutcomeView`, `SegmentChoice`.
- **Carte** : sol, îlots, parcs et eau selon la charte ; trajet de 9 px, partie parcourue à 25 %, taxi en pastille safran de 34 px, ma position en point violet qui pulse (2 s), position périmée = carte grisée à 55 %.
- **Ton** : tutoiement, montants en MAD, bandeau « espèces » aux moments clés, chaque panne a son écran (pictogramme, ce qui s'est passé, ce qui ne change pas).

### Écarts mesurés par rapport aux estimations de la charte

| Point | Constat | Décision |
|---|---|---|
| Safran sur sable | 1,62:1 (et non 1,9) | jamais en texte sur fond clair |
| Rouge `#D92D3A` en texte sur rouge pâle / sable | 4,02 et 4,25 (< 4,5) | encre `dangerInk` `#C42631` (4,81 / 5,08) |
| Vert `#13865B` en texte sur sable | 4,07 | encre `successInk` `#0E7650` |
| Blanc sur rouge / violet en mode sombre | 3,04 et 2,92 | texte sombre `#15131D` en mode sombre |

Les 26 paires de texte sont testées à 4,5:1 minimum en clair et en sombre (`packages/taxi_ui/test/colors_test.dart`).

## Intégration dans les apps (phase 6, première partie)

- `taxi_core` dépend de `taxi_ui` et le réexporte : les deux apps obtiennent thème, composants et carte avec un seul import. `taxiTheme({brightness, locale})` renvoie le thème Blasa ; les apps suivent le thème clair ou sombre du téléphone.
- **Client** : panneau du bas (`BlasaSheet`), cartes de taxi (`TaxiOptionCard`), sélecteur de passagers, bandeau « espèces » dès la réservation acceptée, plaque, avis (`RatingStars`), historique, pannes en `OutcomeView`.
- **Chauffeur** : demande avec décompte de 15 s (`CountdownRing`) et boutons Refuser / Accepter de 64 px, groupes avec avatar, choix de ligne par lignes à fond foncé, nombre de places en `SegmentChoice`, écran « On vérifie tes documents ».
- **Carte** : trajet de 9 px, taxi en pastille safran, ma position en point violet, arrivée en épingle violette, carte grisée à 55 % si la position du taxi est périmée ; tuiles OpenStreetMap inversées en mode sombre en attendant un style maison.
- Textes au tutoiement dans les deux apps et dans les messages d'erreur partagés.

### Arabe et lecture de droite à gauche (phase 6, deuxième partie)

- **Langue** : `TaxiApp` (dans `taxi_core`) suit la langue du téléphone (français par défaut, arabe si le téléphone est en arabe) et refait le thème avec les bonnes polices. Pour une démonstration : `flutter build web --dart-define=BLASA_LANG=ar`.
- **Textes** : `context.t('français', 'arabe')` dans les écrans ; `errorText`, `passengersText`, `seatsText`, `durationText` et `bookingStateText` prennent `ar: true`. Les pluriels arabes sont gérés (راكب واحد، راكبان، 3 ركاب…).
- **Sens** : `Directionality` vient de la langue ; les icônes qui doivent se retourner (sortie) passent par `context.directional`.
- **Choix** : textes dans le code plutôt que fichiers ARB, comme dans les maquettes. Un seul lieu à relire par app, et pas de génération de code à maintenir. Si l'app dépasse deux langues, on passera aux ARB.
- **Limites connues** : les noms de lignes et de directions viennent de l'API, donc restent en français ; la notification Android « Course ouverte » reste en français.
- **Tests** : demande du chauffeur et offre de taxi, en français et en arabe, sans débordement à 320 px.

### Tests golden et mesures

- **Golden** : une planche de 11 composants (`packages/taxi_ui/test/golden_test.dart`), la demande entrante du chauffeur et l'offre de taxi du client, chacune en français, arabe, clair et sombre (4 images par test, dans `test/goldens/`).
- Les images sont faites sous Windows avec la police de test (le texte apparaît en carrés) : elles vérifient la **mise en page**, pas la forme des lettres. Après un changement voulu : `flutter test --update-goldens`.
- **Taille** : `main.dart.js` fait environ 3,3 Mo (client) et 3,2 Mo (chauffeur) en web ; le dossier `build/web` pèse 41 Mo à cause du moteur de rendu. La taille d'un APK et le temps d'image sur un téléphone modeste ne sont **pas mesurés** : il faut le SDK Android et un téléphone.

### Polices embarquées

Les quatre polices sont dans `packages/taxi_ui/assets/fonts/`, sous licence SIL OFL 1.1 (textes dans `assets/fonts/licences/`). Le paquet `google_fonts` est retiré : plus aucun téléchargement à l'ouverture, les apps marchent sans réseau.

| Police | Usage | Fichier | Taille |
|---|---|---|---|
| Bricolage Grotesque | titres et montants (latin) | variable (poids 200 à 800) | 408 Ko |
| Inter | texte (latin) | variable (poids 100 à 900) | 877 Ko |
| Noto Kufi Arabic | titres (arabe) | variable | 434 Ko |
| IBM Plex Sans Arabic | texte (arabe) | 4 fichiers : 400, 500, 600, 700 | 4 × 240 Ko |

Source des fichiers : dépôt `google/fonts` (dossier `ofl`). Les poids des polices variables sont réglés par `fontVariations`. Environ 2,7 Mo ajoutés à chaque app ; on pourra réduire Inter si la taille de l'APK pose problème.

### Reste à faire pour clore la phase 6

| Point | État |
|---|---|
| Relecture arabe par une personne arabophone | à faire : traduction faite par moi, non relue |
| Noms de lignes en arabe côté API, notification Android | à faire |
| Style de carte maison | à faire ; repli actuel : tuiles OSM |
| APK : taille et 60 images/s sur téléphone modeste | à faire : SDK Android et téléphone nécessaires |
