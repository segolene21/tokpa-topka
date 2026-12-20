<p align="center">
  <img src="docs/logo_horizontal.png" alt="Logo Tokpa-Tokpa" width="500">
</p>

# Tokpa-Tokpa

Application mobile pour les usagers des bus Tokpa-Tokpa.

## Fonctionnalités 

1. **Carte** : ma position, les arrêts proches et les bus en service en temps réel
2. **Détail d'un arrêt** : lignes desservies et temps d'arrivée du prochain bus
3. **Lignes et tarifs** : liste des lignes, itinéraire et prix en FCFA
4. **Où aller ?** : arrêt le plus proche, ligne à prendre, prix et temps d'attente

## Organisation du dépôt

```
tokpa-topka/
├── backend/     API REST (Python, FastAPI) et simulateur de bus
├── frontend/    Application mobile (Flutter)
└── docs/        Rapport PDF
```

```
Application chauffeur ──POST position──▶            ◀──GET arrêts, lignes, bus,──  Application client
   (ou simulateur)                       API FastAPI       temps d'arrivée, trajets      (Flutter)
                                             │
                                     donnees.json (arrêts, lignes, tarifs)
                                     + positions des bus en mémoire
```

## Technologies

- **Back** : [FastAPI](https://fastapi.tiangolo.com) (Python)
- **Front** : [Flutter](https://flutter.dev) (Android et iOS), `flutter_map` + OpenStreetMap pour la carte

## Lancer le projet

### 1. Le back (API)

```bash
cd backend
python -m venv .venv
.venv\Scripts\activate          # Windows  (Mac/Linux : source .venv/bin/activate)
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Documentation interactive de l'API : http://127.0.0.1:8000/docs

### 2. Le simulateur de bus (dans un deuxième terminal)

```bash
cd backend
.venv\Scripts\activate
python simulateur.py
```

### 3. Le front (application)

```bash
cd frontend
flutter pub get
flutter run -d chrome        # dans le navigateur, sur le même PC que l'API
```

Sur un émulateur Android, l'application trouve l'API toute seule. Sur un vrai
téléphone (connecté au même Wi-Fi que le PC), il faut lancer l'API avec
`--host 0.0.0.0` et donner l'adresse IP du PC à l'application :

```bash
flutter run --dart-define=API_URL=http://192.168.1.20:8000
```

Détails : [backend/README.md](backend/README.md) et [frontend/README.md](frontend/README.md).

## Comment est calculé le temps d'arrivée ?

Chaque ligne est vue comme une boucle aller-retour (A → B → C → B → A).
Le serveur situe chaque bus sur cette boucle à partir de sa position GPS :
le temps d'arrivée à un arrêt est la distance qui reste jusqu'à l'arrêt
divisée par la vitesse du bus (20 km/h par défaut si le bus est arrêté).

## État du projet

- Les arrêts, lignes et tarifs de `backend/app/data/donnees.json` sont **fictifs** :
  à remplacer par les données relevées sur le terrain.
- Les bus sont simulés par `backend/simulateur.py` en attendant l'application chauffeur.
- L'application Flutter récupère toutes ses données auprès de l'API.
- Captures d'écran de l'application : [docs/captures](docs/captures).

## Contribuer

- Une branche par fonctionnalité : `feature/carte`, `feature/tarifs`, ...
- Ouvrir une pull request vers `main` et la faire relire par un autre membre.