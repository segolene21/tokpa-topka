# Tokpa-Tokpa : application mobile (Flutter)

## Lancer l'application

```bash
flutter pub get
flutter run
flutter test
```

## Organisation du code

```
lib/
  main.dart                     Point d'entrée
  app.dart                      Thème et barre de navigation (Carte, Lignes, Où aller ?)
  models/                       Arret, Ligne, Bus
  data/
    donnees_fictives.dart       Arrêts, lignes, tarifs et bus de test
    transport_repository.dart   Source unique des données + simulation des bus
  services/
    localisation_service.dart   Position GPS du client
  utils/
    circuit.dart                Parcours aller-retour d'une ligne, calcul des passages
    format.dart                 Affichage des distances, durées et prix
  screens/
    carte_screen.dart           Écran 1 : carte, arrêts, bus en direct
    arret_screen.dart           Écran 2 : détail d'un arrêt, prochains bus
    lignes_screen.dart          Écran 3 : liste des lignes et tarifs
    ligne_screen.dart           Écran 3 : détail d'une ligne
    ou_aller_screen.dart        Écran 4 : recherche de trajet
  widgets/                      Éléments réutilisables (badge de ligne, marqueurs)
```

## Branchement sur l'API

Toutes les données passent par `lib/data/transport_repository.dart`.
Pour utiliser l'API du dossier `backend/`, c'est ce fichier qu'il faut
modifier : les écrans n'ont pas à changer.
