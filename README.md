# Tokpa-Tokpa

Application mobile pour les usagers des bus Tokpa-Tokpa.

## Fonctionnalités (version 1)

1. **Carte** : ma position, les arrêts proches et les bus en service en temps réel
2. **Détail d'un arrêt** : lignes desservies et temps d'arrivée du prochain bus
3. **Lignes et tarifs** : liste des lignes, itinéraire et prix en FCFA
4. **Où aller ?** : arrêt le plus proche, ligne à prendre, prix et temps d'attente

## Technologies

- [Flutter](https://flutter.dev) (Android et iOS)
- `flutter_map` + OpenStreetMap pour la carte
- Firebase Firestore pour les données et les positions des bus en temps réel

## Lancer le projet

```bash
flutter pub get
flutter run
```

## Organisation du code

```
lib/
  main.dart                     Point d'entrée
  app.dart                      Thème et barre de navigation (Carte, Lignes, Où aller ?)
  models/                       Arret, Ligne, Bus
  data/
    donnees_fictives.dart       Arrêts, lignes, tarifs et bus de test (À REMPLACER)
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

### Comment est calculé le temps d'arrivée ?

Chaque ligne est vue comme une boucle aller-retour (A → B → C → B → A).
On connaît la position de chaque bus sur cette boucle : le temps d'arrivée
à un arrêt est la distance qui reste jusqu'à l'arrêt divisée par la vitesse
du bus (20 km/h par défaut si le bus est arrêté).

### Données de test

Pour l'instant, les bus sont **simulés** dans `transport_repository.dart`,
et les arrêts, lignes et tarifs de `donnees_fictives.dart` sont **inventés**.
Prochaines étapes :

1. Relever sur le terrain les vrais arrêts (coordonnées GPS), lignes et tarifs.
2. Les stocker dans Firebase Firestore.
3. Créer l'application chauffeur qui envoie la position des bus.
4. Remplacer la simulation par les positions reçues de Firestore.

## Contribuer

- Une branche par fonctionnalité : `feature/carte`, `feature/tarifs`, ...
- Ouvrir une pull request vers `main` et la faire relire par un autre membre.
