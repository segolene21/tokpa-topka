"""Formats des données échangées par l'API (requêtes et réponses JSON)."""

from __future__ import annotations

from datetime import datetime

from pydantic import BaseModel, Field

from .geo import Sens


class Arret(BaseModel):
    id: str = Field(examples=["dantokpa"])
    nom: str = Field(examples=["Marché Dantokpa"])
    lat: float = Field(examples=[6.3725])
    lng: float = Field(examples=[2.4317])
    ligne_ids: list[str] = Field(description="Lignes qui passent par cet arrêt", examples=[["l1", "l2"]])


class Ligne(BaseModel):
    id: str = Field(examples=["l1"])
    numero: str = Field(examples=["1"])
    nom: str = Field(examples=["Marché Dantokpa ⇄ Carrefour Godomey"])
    couleur: str = Field(description="Couleur sur la carte, au format #RRGGBB", examples=["#1E88E5"])
    tarif: int = Field(description="Prix d'un trajet en FCFA", examples=[300])
    arret_ids: list[str] = Field(description="Arrêts dans l'ordre de l'aller")


class LigneDetail(Ligne):
    arrets: list[Arret] = Field(description="Arrêts dans l'ordre de l'aller")


class Bus(BaseModel):
    id: str = Field(examples=["bus1"])
    ligne_id: str = Field(examples=["l1"])
    immatriculation: str = Field(examples=["AB 1234 RB"])
    lat: float
    lng: float
    vitesse: float = Field(description="Vitesse en m/s", examples=[7.0])
    sens: Sens
    direction: str = Field(description="Terminus vers lequel roule le bus", examples=["Carrefour Godomey"])
    progression: float = Field(description="Distance parcourue sur le circuit aller-retour, en mètres")
    derniere_maj: datetime = Field(description="Heure de la dernière position reçue (UTC)")


class BusFlotte(BaseModel):
    id: str = Field(examples=["bus1"])
    ligne_id: str = Field(examples=["l1"])
    immatriculation: str = Field(examples=["AB 1234 RB"])


class PositionBus(BaseModel):
    """Position envoyée par l'application chauffeur (ou le simulateur)."""

    lat: float = Field(ge=-90, le=90, examples=[6.3780])
    lng: float = Field(ge=-180, le=180, examples=[2.4150])
    vitesse: float | None = Field(
        default=None,
        ge=0,
        description="Vitesse en m/s. Si elle est absente, elle est calculée à partir de la position précédente.",
        examples=[7.0],
    )
    sens: Sens | None = Field(
        default=None,
        description="Sens choisi par le chauffeur. Recommandé : sans lui, le serveur le devine "
        "à partir des positions précédentes.",
    )


class Connexion(BaseModel):
    """Identifiants saisis par le chauffeur dans son application."""

    identifiant: str = Field(min_length=1, examples=["chauffeur1"])
    code: str = Field(min_length=1, description="Code personnel donné par l'exploitant")


class ReponseConnexion(BaseModel):
    jeton: str = Field(description="À envoyer avec chaque position, dans l'en-tête Authorization: Bearer <jeton>")
    identifiant: str = Field(examples=["chauffeur1"])
    nom: str = Field(examples=["Chauffeur 1"])


class ProchainBus(BaseModel):
    bus_id: str = Field(examples=["bus2"])
    immatriculation: str = Field(examples=["AB 5678 RB"])
    ligne_id: str = Field(examples=["l1"])
    ligne_numero: str = Field(examples=["1"])
    sens: Sens
    direction: str = Field(examples=["Marché Dantokpa"])
    distance_m: int = Field(description="Distance restante jusqu'à l'arrêt, en mètres", examples=[1850])
    attente_s: int = Field(description="Temps d'attente estimé, en secondes", examples=[264])


class Trajet(BaseModel):
    ligne_id: str
    ligne_numero: str
    tarif: int = Field(description="Prix en FCFA")
    depart: Arret = Field(description="Arrêt où monter, le plus proche du client sur cette ligne")
    arrivee: Arret
    sens: Sens
    direction: str
    marche_m: int = Field(description="Distance à pied jusqu'à l'arrêt de départ, en mètres")
    marche_s: int = Field(description="Temps de marche estimé, en secondes")
    prochain_bus: ProchainBus | None = Field(description="Prochain bus à l'arrêt de départ, dans le bon sens")


class ReponseTrajets(BaseModel):
    destination: Arret
    distance_destination_m: int = Field(description="Distance à vol d'oiseau jusqu'à la destination")
    a_pied: bool = Field(description="Vrai si la destination est à moins de 500 m : mieux vaut marcher")
    trajets: list[Trajet] = Field(description="Trajets directs, du plus court à pied au plus long")
