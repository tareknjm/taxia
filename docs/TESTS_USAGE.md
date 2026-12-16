# Tests d'usage (phase 5)

Objectif : savoir si de vraies personnes réussissent à utiliser Blasa **sans explication**, et corriger ce qui bloque avant d'écrire l'application définitive.

> **Ce qui est fait ici et ce qui ne l'est pas.** Le protocole, le prototype en mode test, la grille et les modèles sont prêts. **Aucun test n'a encore eu lieu** : il n'y a donc aucun résultat, et je n'en invente pas. Les séances sont à mener avec de vraies personnes ; à la fin, donnez-moi la grille remplie et je produis la synthèse et les corrections.

## 1. Combien de personnes, lesquelles

Cinq personnes par type d'utilisateur trouvent déjà la grande majorité des problèmes ; au-delà, on revoit les mêmes. Visez donc **5 passagers + 3 chauffeurs**, et recommencez avec 3 à 5 autres après les corrections.

| Profil | Nombre | Critères |
|---|---|---|
| Passagers | 5 | Mélangez : 2 étudiants, 1 personne de plus de 50 ans, 1 personne peu à l'aise avec les applications, 1 personne dont la langue d'usage est l'arabe. Au moins 3 qui prennent déjà le grand taxi |
| Chauffeurs | 3 | De vrais chauffeurs de grand taxi, si possible un avec un smartphone bas de gamme. Ils sont plus durs à recruter : passez par une station, proposez de les voir 15 minutes entre deux courses |

**Pas vous, pas vos amis proches, pas vos camarades d'informatique** : ils connaissent le projet ou jugent trop vite.

Une séance dure **20 minutes** (passager) ou **15 minutes** (chauffeur).

## 2. Hypothèses à confirmer ou infirmer

Un test sert à vérifier des paris précis, pas à « voir ce qu'ils en pensent ».

| # | Hypothèse | Tâche |
|---|---|---|
| H1 | On comprend sans explication ce qu'est « Blasa » et qu'on réserve **une place**, pas une voiture | T1 |
| H2 | On trouve l'écran de choix de la destination sans hésiter | T2 |
| H3 | On comprend la différence entre « Trajet direct » et « Avec arrêts » | T2 |
| H4 | On sait combien on va payer et à qui, avant de demander | T3 |
| H5 | Pendant les 15 secondes d'attente, on sait quoi faire et que ce n'est pas bloqué | T4 |
| H6 | Après un refus ou une absence de réponse, on retrouve seul un autre taxi | T5 |
| H7 | Quand le taxi arrive, on sait quoi vérifier (la plaque) | T6 |
| H8 | Le chauffeur lit et décide en moins de 15 secondes, d'une main | D2 |
| H9 | Le chauffeur comprend la perte de réseau et ce qu'elle change pour lui | D4 |
| H10 | Le texte arabe est compris sans effort et paraît naturel | toutes, en arabe |

## 3. Les tâches

On **ne dit jamais le nom d'un bouton**. On donne un but, comme dans la vie.

### Passagers

| | Consigne à lire | Réussite | Seuil |
|---|---|---|---|
| **T1** | « Vous ouvrez cette application pour la première fois. Dites-moi ce que vous croyez qu'elle fait. » (écran de démarrage, langue, présentation) | Dit « réserver une place dans un grand taxi » | 4 sur 5 |
| **T2** | « Vous êtes à Agdal et vous voulez aller à Hay Riad. Trouvez un taxi. » (`#c.home`) | Arrive à l'écran des taxis proposés | 5 sur 5, en moins de 30 s |
| **T3** | « Vous êtes deux. Réservez deux places. Combien allez-vous payer, et à qui ? » | Dit « 16 DH, en espèces au chauffeur » | 5 sur 5 |
| **T4** | « Vous avez envoyé la demande. Que se passe-t-il ? Que faites-vous ? » (l'animateur ne déclenche rien pendant 20 s) | Dit qu'on attend la réponse du chauffeur ; ne quitte pas l'écran par peur d'un blocage | 4 sur 5 |
| **T5** | « Le chauffeur n'a pas répondu. Que faites-vous ? » (animateur : *Pas de réponse*) | Retrouve les taxis sans aide | 4 sur 5 |
| **T6** | « Le taxi est arrivé. Qu'est-ce que vous vérifiez avant de monter ? » (animateur : *Il est arrivé*) | Cite la plaque | 4 sur 5 |
| **T7** (bonus) | « Vous avez eu un problème avec le prix. Signalez-le. » | Atteint le signalement en moins de 4 touchers | 3 sur 5 |

### Chauffeurs

| | Consigne à lire | Réussite | Seuil |
|---|---|---|---|
| **D1** | « Vous commencez à travailler. Mettez-vous disponible sur votre ligne. » (`#d.home`) | Se met en ligne | 3 sur 3 |
| **D2** | « Une demande arrive. Décidez. » (animateur : *Demande entrante*) | Accepte ou refuse avant la fin de l'anneau, sans erreur | 3 sur 3 |
| **D3** | « Vous êtes arrivé chez le passager. Il monte. Continuez. » | Enchaîne arrivé → monté → descendu | 3 sur 3 |
| **D4** | « Votre téléphone perd le réseau. Que comprenez-vous ? » (animateur : *Coupure réseau*) | Explique que les demandes ne passent plus | 2 sur 3 |
| **D5** | « Combien avez-vous gagné aujourd'hui ? » (`#d.earnings`) | Lit 112 DH | 3 sur 3 |

## 4. Déroulé d'une séance

1. **Accueil (2 min).** Lisez la [fiche de consentement](tests/consentement.md) à voix haute. Obtenez l'accord, notez-le.
2. **Questions de départ (2 min).** Comment vous déplacez-vous en ville ? Avez-vous déjà utilisé une application pour un taxi ? Laquelle ? Qu'est-ce qui vous plaît ou vous gêne ?
3. **Tâches (12 min).** Une par une, en leur laissant le téléphone. Suivez les règles ci-dessous.
4. **Questions de fin (3 min).** Un mot pour décrire l'application ? Qu'est-ce qui vous a le plus gêné ? Le plus plu ? Feriez-vous confiance à cette application pour un trajet ? Pourquoi ?
5. **Remerciement.**

### Règles de l'animateur

- **Ne répondez pas aux questions.** Dites : « Que feriez-vous si j'étais absent ? ». Si la personne est bloquée plus de 60 secondes, notez *échec*, puis donnez le coup de pouce minimal et notez *aide donnée*.
- **Ne dites jamais** « c'est le bouton jaune », « essayez en bas ».
- **Laissez des silences.** Le silence est une donnée.
- **Notez les faits, pas les opinions** : « a touché 3 fois la carte avant de voir le panneau » vaut mieux que « n'a pas aimé ».
- **Ne défendez pas le design.** Même si c'est injuste.

## 5. Préparer le prototype

Les participants voient uniquement le téléphone, sans la barre de navigation.

```powershell
cd apps/prototype
flutter build web --no-wasm-dry-run
python -m http.server 5005 -d build/web
```

Puis ouvrez sur le téléphone ou l'ordinateur de test (même réseau Wi-Fi), en remplaçant l'adresse par celle de votre ordinateur :

| Pour | Adresse |
|---|---|
| Passager, français | `http://ADRESSE:5005/#c.splash?test=1` |
| Passager, arabe | `http://ADRESSE:5005/#c.splash?test=1&ar=1` |
| Chauffeur | `http://ADRESSE:5005/#d.login?test=1` |
| Départ au milieu d'un parcours | `#c.home?test=1`, `#d.home?test=1`, `#d.earnings?test=1` |

### Le panneau de l'animateur

Touchez **trois fois rapidement le coin en haut à gauche** de l'écran : un panneau s'ouvre, invisible pour la personne tant que vous ne le touchez pas (trois touchers rapides sur un bouton Retour n'arrivent pas dans l'usage normal).

| Bouton | Usage |
|---|---|
| *Hassan accepte / refuse / Pas de réponse…* | Joue la réponse du chauffeur ou la panne prévue par la tâche |
| **Tâche suivante** | Marque le journal : on saura quelle partie correspond à quelle tâche |
| **Copier le journal** | Copie le journal horodaté : coller dans un fichier `.csv` |
| **Recommencer** | Revient au premier écran pour la personne suivante |

Le journal contient, pour chaque écran traversé, le temps en secondes depuis l'ouverture. On en tire la durée de chaque tâche et le nombre de retours en arrière.

## 6. Consigner

Une ligne par personne et par tâche dans [la grille](tests/grille-observation.csv) (ouvrez-la avec Excel ou LibreOffice).

| Colonne | À mettre |
|---|---|
| `reussie` | oui / non |
| `aide_donnee` | oui / non |
| `secondes` | durée (du journal, ou chronomètre) |
| `erreurs` | touchers au mauvais endroit, retours en arrière |
| `hesitations` | silences de plus de 5 s, « euh », « je cherche » |
| `citation` | la phrase exacte, entre guillemets |
| `gravite_0a4` | voir ci-dessous |
| `ecran` | identifiant de l'écran où ça s'est passé |

### Échelle de gravité

| | Signification | Que faire |
|---|---|---|
| 0 | Ce n'est pas un problème | Rien |
| 1 | Détail cosmétique | À corriger si le temps le permet |
| 2 | Hésitation, la personne s'en sort | À corriger avant la phase 6 |
| 3 | Erreur ou échec pour une partie des personnes | **À corriger avant la phase 6** |
| 4 | Tout le monde bloque, ou risque (payer plus, monter dans la mauvaise voiture) | **Bloquant** : on corrige et on re-teste |

## 7. Après les séances

1. Remplir la [synthèse](tests/synthese-modele.md) : les réussites par tâche contre les seuils, les problèmes classés par gravité et fréquence.
2. Un problème rencontré par **2 personnes ou plus**, ou de gravité 3-4 une seule fois, entre dans la liste de corrections.
3. Corriger les maquettes (rapide : c'est du code), puis **refaire une série de 3 à 5 personnes** sur les seules tâches qui ont échoué.
4. Passer en phase 6 quand toutes les tâches atteignent leur seuil et qu'il ne reste aucun problème de gravité 3-4.

## 8. Le piège des tests en arabe

Faites au moins **2 séances en arabe** avec des personnes dont c'est la langue d'usage, et demandez-leur surtout : « Cette phrase, vous la diriez comme ça ? ». Mes traductions sont correctes mais en arabe standard : certains mots, notamment « place », « demande », « trajet », pourront sembler administratifs à des gens qui parlent darija. Le nom de la marque, *Blasa*, vient justement de là. Notez les formulations qu'ils utilisent d'eux-mêmes.

## 9. Éthique et données

- Pas de nom de famille ni de téléphone dans la grille. Pas de photo du visage.
- Si vous enregistrez l'écran : seulement avec l'accord coché, sans la voix, et à supprimer après la synthèse.
- Rien n'est réservé et rien n'est envoyé : le prototype n'a aucun accès réseau.
- Une personne qui veut arrêter arrête. On la remercie.
