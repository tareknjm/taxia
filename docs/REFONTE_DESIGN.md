# Refonte totale : identité, design system et interfaces

Objectif : une application grand public dont la finition rivalise avec inDrive et Uber, sur un produit qui lui reste spécifique : **la place dans un grand taxi partagé**, pas la course privée.

Durée : **7 semaines**, une personne, en parallèle des cours. BF6 (statistiques, simulateur, prévision) reprend après la phase 6, car le simulateur a besoin des écrans définitifs.

## 0. Principes

1. **Ne pas imiter, se positionner.** Uber est noir et sobre, inDrive est vert et centré sur la négociation du prix. Notre différence : la place partagée, le prix fixe de la ligne, le taxi qu'on voit arriver. L'identité doit dire « ligne, partage, confiance », pas « voiture privée ».
2. **Arabe et français dès le premier écran.** Ce n'est pas une option : un marché grand public marocain exige l'arabe, écrit de droite à gauche (RTL). Un design pensé en français puis « traduit » casse. Les maquettes sont donc faites dans les deux sens dès la phase 3.
3. **Téléphones modestes et réseau faible.** La cible utilise des Android d'entrée de gamme, souvent en 3G. Un écran beau mais lent perd contre un écran simple et rapide.
4. **Le chauffeur conduit.** L'app chauffeur est un outil de travail : gros boutons, contraste fort, une décision à la fois. Elle n'a pas la même identité visuelle que l'app client, mais la même famille.
5. **Mesurer avant de décider.** Chaque choix important est confirmé par un test avec de vraies personnes (phase 5), pas par le goût de l'équipe.

## 1. Planning

| Phase | Semaine | Livrables | Critère de fin |
|---|---|---|---|
| 1. Recherche | S1 | Audit de 6 concurrents, 8 à 10 entretiens, personas, parcours | Liste des 10 frictions à résoudre, validée |
| 2. Identité | S1–S2 | Nom, logo, couleurs, typographies, icône d'app | Logo lisible à 16 px, en noir et blanc, en arabe |
| 3. Design system | S2–S3 | Jetons, composants, carte, mouvement, mode sombre | Bibliothèque de 40 composants dans Figma |
| 4. Maquettes | S3–S5 | ~45 écrans client et chauffeur, FR et AR, prototype cliquable | Parcours complets cliquables |
| 5. Tests | S5 | 2 séries de 5 tests d'usage | 80 % des tâches réussies sans aide |
| 6. Implémentation | S5–S7 | Package `taxi_ui`, apps refaites, tests visuels | Apps conformes aux maquettes, 60 images/s |
| 7. Finitions | S7 | Fiches Play Store, page web, kit de marque | Prêt à montrer en soutenance |

### Phase 1 : recherche (S1)

- **Audit concurrent** : inDrive, Uber, Bolt, Careem, Yassir, Heetch. Pour chacun : captures du parcours de réservation, nombre de touches jusqu'à la demande, ce qui est bien, ce qui est lourd. Livrable : un tableau comparatif et les conventions à respecter (l'utilisateur les connaît déjà : bouton principal en bas, carte plein écran, feuille qui remonte).
- **Entretiens** (8 à 10 personnes, 20 minutes chacune) : des gens qui prennent le grand taxi chaque semaine, des chauffeurs, quelques personnes âgées. Questions : comment ils trouvent un taxi aujourd'hui, ce qui les stresse, ce qui leur ferait faire confiance à une app.
- **Personas** (3) : l'étudiante qui fait la même ligne tous les jours, la personne âgée qui n'aime pas payer en ligne, le chauffeur de 50 ans peu à l'aise avec le numérique.
- **Parcours** : réserver, attendre, monter, descendre, noter ; côté chauffeur : ouvrir, accepter, déposer.

### Phase 2 : identité (S1–S2)

1. **Nom.** « Grand Taxi » est un nom commun : impossible à protéger et à retrouver. Trouver un nom court, prononçable en arabe et en français, avec le domaine et le compte Play Store libres. Le dépôt de marque se vérifie à l'OMPIC (à faire par vous).
2. **Pistes de logo** : 3 directions explorées au crayon, 1 retenue. Idées à explorer : la ligne et ses arrêts, la place (siège), un taxi stylisé vu de dessus. À éviter : la voiture générique et le jaune New York.
3. **Livrables logo** : symbole, logotype latin, logotype arabe dessiné pour s'accorder au latin, version monochrome, version minimale (16 px), zone de protection, usages interdits.
4. **Couleurs** : une couleur de marque, un accent, quatre couleurs d'état (succès, alerte, erreur, information). Tout est testé au contraste WCAG AA, en clair et en sombre.
5. **Typographies** : une police latine et une police arabe de la même famille de dessin (pistes : IBM Plex Sans Arabic, Noto Sans Arabic, Cairo). Les chiffres restent lisibles à 16 px.
6. **Icône d'application** : icône adaptative Android, version monochrome (Android 13), icône de notification.

### Phase 3 : design system (S2–S3)

- **Jetons** : couleurs, espacements (grille de 4 px), rayons, ombres, tailles de texte, durées d'animation. Ils deviennent des constantes Flutter uniques.
- **Composants** (≈ 40) : boutons (4 niveaux, états normal, appuyé, désactivé, chargement), champs, sélecteurs de places, cartes de taxi, feuilles du bas, bandeaux d'état, dialogues, notes en étoiles, étiquette de plaque, minuteur de demande, squelettes de chargement.
- **Carte** : c'est ce qui fait « sembler Uber ». Passer des tuiles OpenStreetMap ordinaires à une carte vectorielle au style maison (MapLibre ou Mapbox Style, tuiles Protomaps ou MapTiler) : routes allégées, couleurs de marque, ligne de taxi mise en avant, arrêts lisibles. Prévoir le coût ou l'hébergement des tuiles.
- **Mouvement** : transitions entre écrans, taxi qui glisse au lieu de sauter entre deux positions, feuille qui remonte, retour tactile sur les boutons. Chaque animation sert à expliquer un changement d'état.
- **Mode sombre** : conçu en même temps que le clair, pas ajouté après.
- **Accessibilité** : zones tactiles ≥ 48 px, texte agrandissable jusqu'à 200 %, lecteur d'écran (étiquettes), ne jamais signaler un état par la couleur seule.
- **Illustrations et vides** : un style unique pour les écrans vides, les erreurs et l'accueil.

### Phase 4 : maquettes (S3–S5)

Outil : Figma (gratuit pour un étudiant). Chaque écran est dessiné en français et en arabe, clair et sombre pour les écrans principaux.

**Application client (~25 écrans)**
- Démarrage : écran de lancement, 3 écrans d'accueil, choix de la langue, inscription et connexion (téléphone d'abord, c'est la norme locale), autorisation de localisation expliquée avant la demande système.
- Accueil : carte, « Où allez-vous ? », trajets récents.
- Réservation : choix du départ et de l'arrivée, nombre de passagers, liste des taxis, détail d'un taxi, confirmation, attente de réponse.
- Suivi : taxi accepté, taxi qui arrive, à bord, arrivé, paiement en espèces rappelé.
- Après : note, pourboire d'intention, signalement, reçu.
- Compte : historique, signalements, profil, langue, aide, déconnexion.
- États d'erreur : hors ligne, aucun taxi, demande refusée ou expirée, GPS coupé.

**Application chauffeur (~20 écrans)**
- Démarrage : connexion, dossier en 4 étapes avec photos, suivi de l'examen.
- Accueil : choisir la ligne, les places, démarrer.
- En course : carte, demande entrante plein écran avec minuteur, étapes de chaque groupe, clôture.
- Revenus et historique du jour (jalon BF6).
- États d'erreur : GPS perdu, hors ligne, compte suspendu.

**Prototype** : parcours cliquables de bout en bout, utilisés tels quels pour la phase 5.

### Phase 5 : tests d'usage (S5)

- 5 personnes pour le client, 5 pour le chauffeur, sur le prototype, avec 5 tâches chacune (réserver, annuler, noter, ouvrir une course, accepter une demande).
- On note : tâche réussie ou non, temps, hésitations, phrases prononcées. Cinq personnes suffisent à voir les gros défauts.
- Au moins un test avec une personne qui lit l'arabe seulement et un test sur un téléphone d'entrée de gamme.
- On corrige, puis on refait une série de 5 sur les écrans modifiés.

### Phase 6 : implémentation (S5–S7)

1. **Package `taxi_ui`** (séparé de `taxi_core`) : jetons, thème clair et sombre, composants. Une seule source de vérité pour les deux apps.
2. **Internationalisation** : `flutter_localizations` + fichiers ARB en français et en arabe, `Directionality` partout, icônes qui s'inversent (flèches, retour). Plus aucun texte en dur dans les écrans (aujourd'hui les messages sont dans `messages.dart` : à migrer).
3. **Écrans** : reprise écran par écran, dans l'ordre du parcours client, puis chauffeur.
4. **Carte** : style maison, taxi animé, ligne en surbrillance, repli sur les tuiles actuelles si le fournisseur est indisponible.
5. **Qualité** : tests « golden » (comparaison d'images) sur les composants et les écrans principaux, en clair, sombre, français, arabe ; mesure des performances sur un téléphone modeste ; taille de l'app.
6. **Mise à jour des textes** : relecture par une personne arabophone de formation (une traduction automatique ne suffit pas pour une app publique).

### Phase 7 : finitions (S7)

- Fiches Play Store (titre, description, 8 captures par langue, icône, bannière).
- Page web d'une page (présentation, téléchargement, contact), même identité.
- Kit de marque (PDF d'une page : logo, couleurs, polices, usages).
- Vidéo de démonstration de 60 secondes pour la soutenance.

## 2. Décisions à prendre tout de suite

| Question | Recommandation |
|---|---|
| Nom de l'application | Choisir en S1, avant le logo : tout en dépend |
| Langues au lancement | Français et arabe ; darija écrite en arabe pour les textes courts |
| Connexion | Téléphone + code SMS (le SMS a un coût : prévoir un fournisseur, ou rester sur e-mail pour la soutenance) |
| Fond de carte | Vectoriel au style maison ; vérifier l'hébergement et le prix des tuiles |
| Outil de maquette | Figma |
| Un seul logo pour les deux apps ? | Oui : même symbole, pastille de couleur différente pour « Chauffeur » |

## 3. Répartition du travail

Ce que je peux faire : audit et tableaux, grille d'entretien, pistes de logo en SVG, jetons et thème en code, package `taxi_ui`, migration vers l'internationalisation, composants, écrans Flutter, tests visuels, textes des fiches de store.

Ce que seule une personne peut faire : les entretiens et les tests (il faut de vraies personnes), le choix final du nom et du logo, la vérification de marque à l'OMPIC, la relecture de l'arabe, les photos de téléphone réel, le compte Play Store.

## 4. Risques

| Risque | Parade |
|---|---|
| L'arabe RTL casse les écrans tard dans le projet | Maquettes bilingues dès la phase 4, pas de texte en dur |
| Le logo s'éternise | 3 pistes, 1 tour de retouches, décision fin S2 |
| Carte vectorielle trop chère ou lente | Repli sur les tuiles actuelles, choix testé en S3 |
| Le design « beau » est lent sur un téléphone modeste | Mesure en phase 6, animations réduites si besoin |
| Dérive de périmètre (paiement en ligne, chat, etc.) | Hors périmètre de cette refonte : à noter pour une version 2 |

## 5. Suite

Après la phase 6 : BF6, avec le simulateur affiché dans la nouvelle interface. Ensuite le back-office web (même système de design), le test de charge, les notifications Firebase et le relevé de terrain des lignes.
