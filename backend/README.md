# Tokpa-Tokpa : API (FastAPI)

API REST qui fournit les arrêts, les lignes, les tarifs, la position des bus
en temps réel, les temps d'arrivée et la recherche de trajet.

## Installation et lancement

```bash
python -m venv .venv
.venv\Scripts\activate          # Windows  (Mac/Linux : source .venv/bin/activate)
pip install -r requirements.txt
uvicorn app.main:app --reload
```

- Documentation interactive (Swagger) : http://127.0.0.1:8000/docs
- Pour qu'un téléphone du même réseau Wi-Fi accède à l'API :
  `uvicorn app.main:app --host 0.0.0.0`, puis utiliser l'adresse IP du PC.

Simulateur de bus, dans un deuxième terminal :

```bash
python simulateur.py                  # se connecte comme chauffeur1, envoie toutes les 2 s
python simulateur.py --intervalle 1   # plus rapide
```

Tests :

```bash
pytest
```

## Organisation

```
app/
  main.py          Routes de l'API
  schemas.py       Format des requêtes et réponses JSON
  reseau.py        Arrêts, lignes, positions des bus et calculs
  geo.py           Distances, parcours aller-retour, projection GPS
  data/
    donnees.json   Arrêts, lignes, tarifs et bus du réseau
  chauffeurs.py    Connexion des chauffeurs (codes protégés, jetons)
simulateur.py      Fait rouler des bus virtuels en envoyant leur position à l'API
ajouter_chauffeur.py  Enregistre un nouveau chauffeur et lui crée un code personnel
tests/             Tests automatiques (pytest)
```

## Routes

| Méthode | Route | Rôle |
|---|---|---|
| GET | `/arrets` | Liste des arrêts |
| GET | `/arrets/{id}` | Détail d'un arrêt |
| GET | `/arrets/{id}/prochains-bus` | Prochains bus et temps d'attente (filtres : `ligne`, `sens`) |
| GET | `/lignes` | Lignes et tarifs |
| GET | `/lignes/{id}` | Détail d'une ligne avec ses arrêts |
| GET | `/bus` | Bus en service et leur position (filtre : `ligne`) |
| GET | `/flotte` | Liste de tous les bus du réseau, en service ou non |
| POST | `/chauffeurs/connexion` | Connexion d'un chauffeur : renvoie un jeton |
| POST | `/bus/{id}/position` | Le chauffeur connecté envoie la position du bus (jeton obligatoire) |
| GET | `/trajets?destination=…&lat=…&lng=…` | Comment aller à un arrêt depuis la position du client |

Un identifiant inconnu renvoie une erreur **404**, une donnée invalide
(par exemple une latitude de 200) une erreur **422**, un envoi de position sans
jeton valide une erreur **401**.

### Connexion des chauffeurs

Seuls les chauffeurs enregistrés par l'exploitant peuvent envoyer la position
d'un bus. Les comptes sont dans `app/data/donnees.json` (liste `chauffeurs`) : le
code personnel n'y est jamais en clair, seule une empreinte PBKDF2-SHA256 est
gardée. Les voyageurs n'ont jamais besoin de se connecter.

```http
POST /chauffeurs/connexion
Content-Type: application/json

{ "identifiant": "chauffeur1", "code": "977209" }
```

La réponse contient un `jeton`, à envoyer avec chaque position dans l'en-tête
`Authorization: Bearer <jeton>`. Dans la documentation interactive (`/docs`),
le bouton **Authorize** permet de coller ce jeton.

Comptes de démonstration :

| Identifiant | Code |
|---|---|
| chauffeur1 | 977209 |
| chauffeur2 | 146926 |
| chauffeur3 | 826052 |
| chauffeur4 | 598236 |
| chauffeur5 | 676420 |
| chauffeur6 | 249456 |

Enregistrer un nouveau chauffeur :

```bash
python ajouter_chauffeur.py chauffeur7 "Nom du chauffeur"
```

### Exemple : envoyer la position d'un bus

```http
POST /bus/bus1/position
Content-Type: application/json
Authorization: Bearer <jeton>

{ "lat": 6.3780, "lng": 2.4150, "vitesse": 7.0, "sens": "aller" }
```

`vitesse` (m/s) et `sens` (`aller` ou `retour`) sont facultatifs : sans eux,
le serveur calcule la vitesse à partir de la position précédente et devine le sens.

### Exemple : prochains bus à un arrêt

```http
GET /arrets/etoile_rouge/prochains-bus?ligne=l1
```

```json
[
  {
    "bus_id": "bus1",
    "immatriculation": "AB 1234 RB",
    "ligne_id": "l1",
    "ligne_numero": "1",
    "sens": "aller",
    "direction": "Carrefour Godomey",
    "distance_m": 2107,
    "attente_s": 301
  }
]
```

## Fonctionnement

1. **Données fixes.** Les arrêts, lignes, tarifs et bus sont lus dans `donnees.json` au démarrage.
2. **Positions.** Chaque bus envoie sa position GPS toutes les quelques secondes.
   Un bus silencieux depuis plus de 2 minutes n'est plus considéré en service.
   Les positions sont gardées en mémoire.
3. **Situer le bus sur sa ligne.** Chaque ligne est une boucle aller-retour
   (A → B → C → B → A). La position GPS est projetée sur ce tracé pour obtenir
   la « progression » du bus, c'est-à-dire la distance parcourue depuis A.
   L'aller et le retour passent aux mêmes endroits : le sens est donné par le
   chauffeur, ou déduit des positions précédentes.
4. **Temps d'arrivée.** Distance restante jusqu'à l'arrêt sur la boucle, divisée
   par la vitesse du bus (20 km/h par défaut si le bus est arrêté).
5. **Trajets.** Pour chaque ligne qui dessert la destination, l'arrêt de départ est
   l'arrêt de cette ligne le plus proche du client. Si la destination est à moins
   de 500 m, l'API indique qu'il vaut mieux marcher.

## Limites

- Les arrêts sont reliés en ligne droite, pas par les vraies routes.
- Seuls les trajets directs sont proposés (pas de changement de ligne).
- Les positions sont perdues au redémarrage du serveur.
