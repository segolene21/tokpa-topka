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
  main.dart        Point d'entrée de l'application
```

## Contribuer

- Une branche par fonctionnalité : `feature/carte`, `feature/tarifs`, ...
- Ouvrir une pull request vers `main` et la faire relire par un autre membre.
