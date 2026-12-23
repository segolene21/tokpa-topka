"""API Tokpa-Tokpa : arrêts, lignes, tarifs et bus en temps réel.

Lancement :  uvicorn app.main:app --reload
Documentation interactive :  http://127.0.0.1:8000/docs
"""

from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from . import schemas
from .geo import Sens
from .chauffeurs import Chauffeur
from .reseau import ErreurIntrouvable, Reseau

reseau = Reseau()

app = FastAPI(
    title="API Tokpa-Tokpa",
    description=(
        "API des bus Tokpa-Tokpa de Cotonou.\n\n"
        "- **Clients** : arrêts, lignes, tarifs, bus en direct, temps d'arrivée et recherche de trajet.\n"
        "- **Chauffeurs** : connexion, puis envoi de la position GPS du bus. "
        "Les voyageurs, eux, n'ont jamais besoin de se connecter."
    ),
    openapi_tags=[
        {"name": "Arrêts", "description": "Points d'arrêt et prochains passages"},
        {"name": "Lignes", "description": "Lignes de bus et tarifs"},
        {"name": "Bus", "description": "Positions des bus en temps réel"},
        {"name": "Trajets", "description": "Recherche d'un trajet vers une destination"},
        {"name": "Chauffeurs", "description": "Connexion des chauffeurs enregistrés"},
    ],
)

# Autorise l'application Flutter (y compris en version web) à appeler l'API.
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


@app.exception_handler(ErreurIntrouvable)
async def introuvable(_: Request, exc: ErreurIntrouvable) -> JSONResponse:
    return JSONResponse(status_code=404, content={"detail": str(exc)})


_bearer = HTTPBearer(auto_error=False, description="Jeton obtenu avec POST /chauffeurs/connexion")


def chauffeur_connecte(
    identifiants: HTTPAuthorizationCredentials | None = Depends(_bearer),
) -> Chauffeur:
    """Refuse la requête si elle ne vient pas d'un chauffeur connecté."""
    chauffeur = identifiants and reseau.chauffeurs.chauffeur_du_jeton(identifiants.credentials)
    if not chauffeur:
        raise HTTPException(
            status_code=401,
            detail="Connexion du chauffeur requise",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return chauffeur


@app.get("/", include_in_schema=False)
def accueil() -> dict:
    return {"api": "Tokpa-Tokpa", "documentation": "/docs"}


# ----------------------------------------------------------------------
# Arrêts
# ----------------------------------------------------------------------


@app.get("/arrets", tags=["Arrêts"], summary="Liste des arrêts")
def liste_arrets() -> list[schemas.Arret]:
    return reseau.liste_arrets()


@app.get("/arrets/{arret_id}", tags=["Arrêts"], summary="Détail d'un arrêt")
def detail_arret(arret_id: str) -> schemas.Arret:
    return reseau.arret(arret_id)


@app.get(
    "/arrets/{arret_id}/prochains-bus",
    tags=["Arrêts"],
    summary="Prochains bus à un arrêt",
    description="Bus en service qui vont passer à cet arrêt, avec le temps d'attente estimé, "
    "du plus proche au plus éloigné.",
)
def prochains_bus(
    arret_id: str,
    ligne: str | None = Query(None, description="Ne garder que cette ligne (ex. : l1)"),
    sens: Sens | None = Query(None, description="Ne garder que ce sens"),
) -> list[schemas.ProchainBus]:
    return reseau.prochains_bus(arret_id, ligne, sens)


# ----------------------------------------------------------------------
# Lignes
# ----------------------------------------------------------------------


@app.get("/lignes", tags=["Lignes"], summary="Liste des lignes et de leurs tarifs")
def liste_lignes() -> list[schemas.Ligne]:
    return reseau.liste_lignes()


@app.get("/lignes/{ligne_id}", tags=["Lignes"], summary="Détail d'une ligne avec ses arrêts")
def detail_ligne(ligne_id: str) -> schemas.LigneDetail:
    return reseau.ligne_detail(ligne_id)


# ----------------------------------------------------------------------
# Bus
# ----------------------------------------------------------------------


@app.get(
    "/bus",
    tags=["Bus"],
    summary="Bus en service",
    description="Position actuelle des bus qui ont envoyé leur position depuis moins de 2 minutes.",
)
def liste_bus(ligne: str | None = Query(None, description="Ne garder que cette ligne")) -> list[schemas.Bus]:
    bus = reseau.bus_en_service()
    return [b for b in bus if ligne is None or b.ligne_id == ligne]


@app.get("/flotte", tags=["Bus"], summary="Tous les bus du réseau",
         description="Liste de tous les bus, en service ou non. Utilisée par l'application chauffeur.")
def flotte() -> list[schemas.BusFlotte]:
    return [schemas.BusFlotte(**b) for b in reseau.bus.values()]


@app.post(
    "/bus/{bus_id}/position",
    tags=["Bus"],
    summary="Envoyer la position d'un bus",
    description="Appelée toutes les quelques secondes par l'application chauffeur "
    "(ou par le simulateur). Le serveur situe le bus sur sa ligne pour calculer "
    "les temps d'arrivée. Réservée aux chauffeurs connectés (jeton obtenu avec "
    "POST /chauffeurs/connexion).",
)
def envoyer_position(
    bus_id: str,
    position: schemas.PositionBus,
    _chauffeur: Chauffeur = Depends(chauffeur_connecte),
) -> schemas.Bus:
    return reseau.enregistrer_position(bus_id, position)


# ----------------------------------------------------------------------
# Trajets
# ----------------------------------------------------------------------


@app.get(
    "/trajets",
    tags=["Trajets"],
    summary="Comment aller à un arrêt ?",
    description="Pour chaque ligne directe vers la destination : l'arrêt où monter (le plus "
    "proche du client), la direction, le prix, le temps de marche et le prochain bus.",
)
def trajets(
    destination: str = Query(description="Identifiant de l'arrêt de destination", examples=["godomey"]),
    lat: float = Query(ge=-90, le=90, description="Latitude du client", examples=[6.3655]),
    lng: float = Query(ge=-180, le=180, description="Longitude du client", examples=[2.4220]),
) -> schemas.ReponseTrajets:
    return reseau.trajets_vers(destination, lat, lng)


# ----------------------------------------------------------------------
# Chauffeurs
# ----------------------------------------------------------------------


@app.post(
    "/chauffeurs/connexion",
    tags=["Chauffeurs"],
    summary="Connexion d'un chauffeur",
    description="Vérifie l'identifiant et le code personnel du chauffeur, puis renvoie un jeton "
    "à joindre à chaque envoi de position.",
)
def connexion(identifiants: schemas.Connexion) -> schemas.ReponseConnexion:
    resultat = reseau.chauffeurs.connecter(identifiants.identifiant, identifiants.code)
    if resultat is None:
        raise HTTPException(status_code=401, detail="Identifiant ou code incorrect")
    jeton, chauffeur = resultat
    return schemas.ReponseConnexion(jeton=jeton, identifiant=chauffeur.identifiant, nom=chauffeur.nom)
