"""API Tokpa-Tokpa : arrêts, lignes, tarifs et bus en temps réel.

Lancement :  uvicorn app.main:app --reload
Documentation interactive :  http://127.0.0.1:8000/docs
"""

from fastapi import FastAPI, Query, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from . import schemas
from .geo import Sens
from .reseau import ErreurIntrouvable, Reseau

reseau = Reseau()

app = FastAPI(
    title="API Tokpa-Tokpa",
    description=(
        "API des bus Tokpa-Tokpa de Cotonou.\n\n"
        "- **Clients** : arrêts, lignes, tarifs, bus en direct, temps d'arrivée et recherche de trajet.\n"
        "- **Chauffeurs** : envoi de la position GPS du bus."
    ),
    openapi_tags=[
        {"name": "Arrêts", "description": "Points d'arrêt et prochains passages"},
        {"name": "Lignes", "description": "Lignes de bus et tarifs"},
        {"name": "Bus", "description": "Positions des bus en temps réel"},
        {"name": "Trajets", "description": "Recherche d'un trajet vers une destination"},
    ],
)

# Autorise l'application Flutter (y compris en version web) à appeler l'API.
app.add_middleware(CORSMiddleware, allow_origins=["*"], allow_methods=["*"], allow_headers=["*"])


@app.exception_handler(ErreurIntrouvable)
async def introuvable(_: Request, exc: ErreurIntrouvable) -> JSONResponse:
    return JSONResponse(status_code=404, content={"detail": str(exc)})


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
    "les temps d'arrivée.",
)
def envoyer_position(bus_id: str, position: schemas.PositionBus) -> schemas.Bus:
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

