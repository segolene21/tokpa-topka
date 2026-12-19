# Tokpa-Tokpa : application mobile (Flutter)

## Lancer l'application

L'API (dossier `backend/`) doit tourner avant de lancer l'application.

```bash
flutter pub get
flutter run -d chrome
flutter test
```

### Adresse de l'API

| Où tourne l'application | Adresse utilisée |
|---|---|
| Navigateur, Windows, simulateur iOS | `http://127.0.0.1:8000` (automatique) |
| Émulateur Android | `http://10.0.2.2:8000` (automatique) |
| Vrai téléphone | l'adresse IP du PC : `flutter run --dart-define=API_URL=http://192.168.1.20:8000` |

Pour un vrai téléphone, lancer l'API avec `uvicorn app.main:app --host 0.0.0.0`
et mettre le téléphone sur le même Wi-Fi que le PC.

## Organisation du code

```
lib/
  main.dart                     Point d'entrée
  app.dart                      Chargement des données, thème et barre de navigation
  config.dart                   Adresse de l'API
  models/                       Arret, Ligne, Bus, ProchainBus, Trajet (lus depuis le JSON)
  data/
    transport_repository.dart   Source unique des données : appels à l'API
  services/
    api_client.dart             Requêtes HTTP et messages d'erreur
    localisation_service.dart   Position GPS du client
  utils/
    geo.dart                    Distance entre deux points
    format.dart                 Affichage des distances, durées et prix
  screens/
    carte_screen.dart           Écran 1 : carte, arrêts, bus en direct
    arret_screen.dart           Écran 2 : détail d'un arrêt, prochains bus
    lignes_screen.dart          Écran 3 : liste des lignes et tarifs
    ligne_screen.dart           Écran 3 : détail d'une ligne
    ou_aller_screen.dart        Écran 4 : recherche de trajet
  widgets/                      Éléments réutilisables (badge de ligne, marqueurs)
```

## Échanges avec l'API

Toutes les données passent par `lib/data/transport_repository.dart` :

| Écran | Appels à l'API |
|---|---|
| Démarrage | `GET /arrets`, `GET /lignes` |
| Carte, détail d'une ligne | `GET /bus` toutes les 3 secondes |
| Détail d'un arrêt | `GET /arrets/{id}/prochains-bus` toutes les 3 secondes |
| Où aller ? | `GET /trajets` toutes les 3 secondes |

Si l'API ne répond pas, l'application affiche un message et un bouton « Réessayer ».
