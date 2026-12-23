<p align="center">
  <img src="docs/logo_horizontal.png" alt="Logo Tokpa-Tokpa" width="500">
</p>

# Tokpa-Tokpa

Applications mobiles pour les bus Tokpa-Tokpa de Cotonou : une appli pour les
**clients**, qui voient les bus en temps réel, et une appli pour les **chauffeurs**,
qui envoient la position de leur bus.

📄 **Rapport du projet** (contexte, fonctionnement de l'API, équipe) : [docs/rapport.pdf](docs/rapport.pdf)

<p align="center">
  <img src="docs/captures/1-carte.png" alt="Carte" width="200">
  <img src="docs/captures/2-arret.png" alt="Arrêt" width="200">
  <img src="docs/captures/3-lignes-et-tarifs.png" alt="Lignes et tarifs" width="200">
  <img src="docs/captures/4-ou-aller.png" alt="Où aller ?" width="200">
</p>

## Fonctionnalités

### Application client

1. **Écran d'ouverture** animé avec le bus du logo
2. **Carte** : ma position, les arrêts et les bus en service en temps réel, avec un
   **filtre par ligne** et l'**arrêt le plus proche** avec son prochain bus
3. **Détail d'un arrêt** : lignes desservies et temps d'arrivée des prochains bus
4. **Lignes et tarifs** : liste des lignes, itinéraire et prix en FCFA
5. **Où aller ?** : deux cases, « Où êtes-vous ? » et « Où allez-vous ? », avec des raccourcis
   (ma position, favoris, derniers arrêts) et un bouton ⇅ pour le trajet retour ; puis arrêt
   où monter, ligne à prendre, prix, temps de marche et d'attente
6. **Arrêts favoris** : enregistrés sur le téléphone, affichés en haut de « Où aller ? »
7. **Sans partager sa position** : tout fonctionne. Dans « Où aller ? », le voyageur
   choisit l'arrêt où il est (« Où êtes-vous ? ») et celui où il va, et voit
   les lignes disponibles. Sur la carte, un bouton « Choisir mon trajet » l'y emmène
8. **À propos** : présentation du projet et de l'équipe

### Application chauffeur

1. Le chauffeur se **connecte** avec l'identifiant et le code personnel donnés par
   l'exploitant (les voyageurs, eux, n'ont jamais besoin de se connecter)
2. Il choisit sa **ligne**, son **bus** et son **sens** (aller ou retour) ;
   la liste des bus vient de l'API (`GET /flotte`)
3. Il appuie sur **Démarrer le service** : le téléphone envoie sa position GPS à l'API
   toutes les 2 secondes, et le bus apparaît sur la carte des clients.
   L'appli doit rester ouverte à l'écran pendant le service.
4. L'écran dit simplement si tout va bien (« les voyageurs voient ton bus »)
5. **Les fois suivantes**, l'appli se souvient de l'identifiant, de la ligne, du bus et
   du sens : le chauffeur tape son code et démarre en un seul appui (« Mon bus »)

<p align="center">
  <img src="docs/captures/6-chauffeur-connexion.png" alt="Connexion du chauffeur" width="200">
  <img src="docs/captures/7-chauffeur-ligne-bus.png" alt="Choix de la ligne et du bus" width="200">
  <img src="docs/captures/8-chauffeur-service.png" alt="Service en cours" width="200">
  <img src="docs/captures/9-chauffeur-mon-bus.png" alt="Les fois suivantes : démarrage en un appui" width="200">
</p>

## Organisation du dépôt

```
tokpa-topka/
├── backend/     API REST (Python, FastAPI) et simulateur de bus
├── frontend/    Application client (Flutter)
├── chauffeur/   Application chauffeur (Flutter)
└── docs/        Rapport PDF et captures d'écran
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
- **Front** : [Flutter](https://flutter.dev) (Android, iOS et web) pour les deux applications,
  `flutter_map` + OpenStreetMap pour la carte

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

### 2. Des bus qui roulent : le simulateur **ou** l'appli chauffeur

**Option A : le simulateur** (dans un deuxième terminal). Il fait rouler tous
les bus du réseau en envoyant de fausses positions GPS à l'API.

```bash
cd backend
.venv\Scripts\activate
python simulateur.py
```

**Option B : l'appli chauffeur** (dans un deuxième terminal), pour piloter un bus
soi-même.

```bash
cd chauffeur
flutter pub get
flutter run -d chrome
```

Dans l'appli, se connecter avec un des comptes chauffeur ci-dessous, choisir une
ligne, un bus et un sens, puis **Démarrer le service**. L'adresse de l'API se règle
avec le bouton ⚙ (Réglages) de l'écran de connexion (par défaut `http://127.0.0.1:8000`).

Comptes chauffeur de démonstration :

| Identifiant | Code |
|---|---|
| chauffeur1 | 977209 |
| chauffeur2 | 146926 |
| chauffeur3 | 826052 |
| chauffeur4 | 598236 |
| chauffeur5 | 676420 |
| chauffeur6 | 249456 |

Pour enregistrer un nouveau chauffeur : `python ajouter_chauffeur.py chauffeur7 "Nom"`
dans le dossier `backend` (le script affiche son code personnel une seule fois).

> Ne pas utiliser le simulateur et l'appli chauffeur en même temps pour **le même
> bus** : les deux enverraient des positions différentes et le bus sauterait d'un
> endroit à l'autre.

> Sur un PC, la position GPS n'est pas à Cotonou. Pour simuler une position dans
> Chrome : F12 → **⋮** → **More tools** → **Sensors** → **Location**, puis entrer
> par exemple `6.3712` / `2.4232` (Zongo).

### 3. L'application client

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

Détails : [backend/README.md](backend/README.md), [frontend/README.md](frontend/README.md)
et [chauffeur/README.md](chauffeur/README.md).

## Comment est calculé le temps d'arrivée ?

Chaque ligne est vue comme une boucle aller-retour (A → B → C → B → A).
Le serveur situe chaque bus sur cette boucle à partir de sa position GPS :
le temps d'arrivée à un arrêt est la distance qui reste jusqu'à l'arrêt
divisée par la vitesse du bus (20 km/h par défaut si le bus est arrêté).

## État du projet

- Le réseau compte 25 arrêts, 7 lignes et 12 bus, à Cotonou et Abomey-Calavi. Il est décrit
  dans `backend/app/data/donnees.json` : ajouter un arrêt, une ligne ou un bus ne demande
  aucune modification du code.
- Les bus roulent grâce au simulateur (`backend/simulateur.py`) ou à l'application chauffeur.
- Les deux applications récupèrent toutes leurs données auprès de l'API.
- Tests : `pytest` dans `backend/` (35 tests), `flutter test` dans `frontend/` (12 tests).

## Équipe

| Membre | Contribution |
|---|---|
| Ségolène DEGUI | Coordination, API, application client, écran d'ouverture |
| Hans TALABI | API : route `/flotte` et données de test |
| Eloïne ADJE | Application chauffeur |
| Dulcina DAVID | Arrêts favoris |
| Eriel ATTINKANME | Logo et icône de l'application |
| Parmenas ASSOSSOU | Données réelles : arrêts, lignes et tarifs |

## Contribuer

- Une branche par fonctionnalité : `feature/carte`, `feature/tarifs`, ...
- Ouvrir une pull request vers `main` et la faire relire par un autre membre.