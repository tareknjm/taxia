# Blasa — application unique

Une seule application pour les deux usages ; le compte choisit l'espace après connexion.

- `lib/client/` : passager — trajet sur la carte, recherche, réservation, suivi du taxi, note et signalement.
- `lib/driver/` : chauffeur — dossier, ouverture de course, créneaux conseillés, demandes, conduite.
- `lib/main.dart` : aiguillage selon le rôle ; les comptes d'administration sont renvoyés vers l'espace web.

Sur le web, l'application est servie par l'API (même adresse) : `.\scripts\blasa.ps1` à la racine.
