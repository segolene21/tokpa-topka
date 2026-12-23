"""Le réseau de bus : arrêts, lignes, positions des bus et calculs.

Les arrêts, lignes et bus sont chargés depuis `data/donnees.json`.
Les positions des bus sont gardées en mémoire : elles sont perdues quand
le serveur redémarre, ce qui est normal pour des positions en temps réel.
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path

from . import schemas
from .chauffeurs import Chauffeurs
from .geo import VITESSE_MARCHE, Circuit, Point, Sens, distance, duree_trajet

FICHIER_DONNEES = Path(__file__).parent / "data" / "donnees.json"

# Un bus qui n'a pas envoyé sa position depuis ce délai n'est plus « en service ».
DELAI_HORS_SERVICE = timedelta(minutes=2)

# En dessous de cette distance, on conseille d'aller à pied.
DISTANCE_A_PIED = 500  # mètres


class ErreurIntrouvable(Exception):
    """Un arrêt, une ligne ou un bus demandé n'existe pas."""


@dataclass
class _EtatBus:
    position: Point
    vitesse: float
    progression: float
    derniere_maj: datetime


class Reseau:
    def __init__(self, fichier: Path = FICHIER_DONNEES):
        donnees = json.loads(fichier.read_text(encoding="utf-8"))
        self.arrets: dict[str, dict] = {a["id"]: a for a in donnees["arrets"]}
        self.lignes: dict[str, dict] = {l["id"]: l for l in donnees["lignes"]}
        self.bus: dict[str, dict] = {b["id"]: b for b in donnees["bus"]}
        self.chauffeurs = Chauffeurs(donnees.get("chauffeurs", []))
        positions = {a["id"]: (a["lat"], a["lng"]) for a in donnees["arrets"]}
        self.circuits = {l["id"]: Circuit(l["arret_ids"], positions) for l in donnees["lignes"]}
        self._etats: dict[str, _EtatBus] = {}

    # ------------------------------------------------------------------
    # Accès aux données
    # ------------------------------------------------------------------

    def arret(self, arret_id: str) -> schemas.Arret:
        a = self.arrets.get(arret_id)
        if a is None:
            raise ErreurIntrouvable(f"Arrêt inconnu : {arret_id}")
        return schemas.Arret(
            id=a["id"],
            nom=a["nom"],
            lat=a["lat"],
            lng=a["lng"],
            ligne_ids=[l["id"] for l in self.lignes.values() if arret_id in l["arret_ids"]],
        )

    def liste_arrets(self) -> list[schemas.Arret]:
        return [self.arret(i) for i in self.arrets]

    def ligne(self, ligne_id: str) -> schemas.Ligne:
        l = self._ligne_brute(ligne_id)
        premier, dernier = self.arrets[l["arret_ids"][0]], self.arrets[l["arret_ids"][-1]]
        return schemas.Ligne(
            id=l["id"],
            numero=l["numero"],
            nom=f"{premier['nom']} ⇄ {dernier['nom']}",
            couleur=l["couleur"],
            tarif=l["tarif"],
            arret_ids=l["arret_ids"],
        )

    def ligne_detail(self, ligne_id: str) -> schemas.LigneDetail:
        ligne = self.ligne(ligne_id)
        return schemas.LigneDetail(
            **ligne.model_dump(), arrets=[self.arret(i) for i in ligne.arret_ids]
        )

    def liste_lignes(self) -> list[schemas.Ligne]:
        return [self.ligne(i) for i in self.lignes]

    def direction(self, ligne_id: str, sens: Sens) -> str:
        """Nom du terminus vers lequel roule un bus dans ce sens."""
        ids = self._ligne_brute(ligne_id)["arret_ids"]
        return self.arrets[ids[-1] if sens == Sens.aller else ids[0]]["nom"]

    def _ligne_brute(self, ligne_id: str) -> dict:
        l = self.lignes.get(ligne_id)
        if l is None:
            raise ErreurIntrouvable(f"Ligne inconnue : {ligne_id}")
        return l

    # ------------------------------------------------------------------
    # Positions des bus
    # ------------------------------------------------------------------

    def enregistrer_position(
        self, bus_id: str, position: schemas.PositionBus, maintenant: datetime | None = None
    ) -> schemas.Bus:
        """Enregistre la position envoyée par un bus et la situe sur sa ligne."""
        infos = self.bus.get(bus_id)
        if infos is None:
            raise ErreurIntrouvable(f"Bus inconnu : {bus_id}")
        maintenant = maintenant or datetime.now(timezone.utc)
        circuit = self.circuits[infos["ligne_id"]]
        point = (position.lat, position.lng)

        precedent = self._etats.get(bus_id)
        if precedent is not None and maintenant - precedent.derniere_maj > DELAI_HORS_SERVICE:
            precedent = None  # le bus reprend son service : on repart de zéro
        progression = circuit.projeter(
            point, precedent.progression if precedent else None, position.sens
        )

        vitesse = position.vitesse
        if vitesse is None:
            vitesse = 0.0
            if precedent is not None:
                secondes = (maintenant - precedent.derniere_maj).total_seconds()
                if secondes > 0:
                    vitesse = distance(precedent.position, point) / secondes

        self._etats[bus_id] = _EtatBus(point, vitesse, progression, maintenant)
        return self._bus(bus_id)

    def bus_en_service(self, maintenant: datetime | None = None) -> list[schemas.Bus]:
        """Bus qui ont envoyé leur position récemment."""
        maintenant = maintenant or datetime.now(timezone.utc)
        return [
            self._bus(bus_id)
            for bus_id, etat in self._etats.items()
            if maintenant - etat.derniere_maj <= DELAI_HORS_SERVICE
        ]

    def _bus(self, bus_id: str) -> schemas.Bus:
        infos, etat = self.bus[bus_id], self._etats[bus_id]
        sens = self.circuits[infos["ligne_id"]].sens_a(etat.progression)
        return schemas.Bus(
            id=bus_id,
            ligne_id=infos["ligne_id"],
            immatriculation=infos["immatriculation"],
            lat=etat.position[0],
            lng=etat.position[1],
            vitesse=round(etat.vitesse, 2),
            sens=sens,
            direction=self.direction(infos["ligne_id"], sens),
            progression=round(etat.progression, 1),
            derniere_maj=etat.derniere_maj,
        )

    # ------------------------------------------------------------------
    # Calculs pour le client
    # ------------------------------------------------------------------

    def prochains_bus(
        self,
        arret_id: str,
        ligne_id: str | None = None,
        sens: Sens | None = None,
        maintenant: datetime | None = None,
    ) -> list[schemas.ProchainBus]:
        """Bus qui vont passer à l'arrêt, du plus proche au plus éloigné."""
        self.arret(arret_id)  # vérifie que l'arrêt existe
        if ligne_id is not None:
            self._ligne_brute(ligne_id)
        resultats = []
        for bus in self.bus_en_service(maintenant):
            if ligne_id is not None and bus.ligne_id != ligne_id:
                continue
            passage = self.circuits[bus.ligne_id].prochain_passage(arret_id, bus.progression, sens)
            if passage is None:
                continue
            resultats.append(
                schemas.ProchainBus(
                    bus_id=bus.id,
                    immatriculation=bus.immatriculation,
                    ligne_id=bus.ligne_id,
                    ligne_numero=self.lignes[bus.ligne_id]["numero"],
                    sens=passage.sens,
                    direction=self.direction(bus.ligne_id, passage.sens),
                    distance_m=round(passage.distance),
                    attente_s=duree_trajet(passage.distance, bus.vitesse),
                )
            )
        return sorted(resultats, key=lambda p: p.attente_s)

    def trajets_vers(
        self, destination_id: str, lat: float, lng: float, maintenant: datetime | None = None
    ) -> schemas.ReponseTrajets:
        """Trajets directs (sans changement) depuis la position du client.

        Pour chaque ligne qui dessert la destination, on choisit l'arrêt de
        cette ligne le plus proche du client.
        """
        destination = self.arret(destination_id)
        client = (lat, lng)
        trajets = []
        for ligne_id in destination.ligne_ids:
            ids = self.lignes[ligne_id]["arret_ids"]
            candidats = [i for i in ids if i != destination_id]
            if not candidats:
                continue
            depart_id = min(candidats, key=lambda i: distance(client, self._point(i)))
            sens = Sens.aller if ids.index(destination_id) > ids.index(depart_id) else Sens.retour
            marche = distance(client, self._point(depart_id))
            prochains = self.prochains_bus(depart_id, ligne_id, sens, maintenant)
            ligne = self.lignes[ligne_id]
            trajets.append(
                schemas.Trajet(
                    ligne_id=ligne_id,
                    ligne_numero=ligne["numero"],
                    tarif=ligne["tarif"],
                    depart=self.arret(depart_id),
                    arrivee=destination,
                    sens=sens,
                    direction=self.direction(ligne_id, sens),
                    marche_m=round(marche),
                    marche_s=round(marche / VITESSE_MARCHE),
                    prochain_bus=prochains[0] if prochains else None,
                )
            )
        trajets.sort(key=lambda t: t.marche_m)
        distance_destination = distance(client, self._point(destination_id))
        return schemas.ReponseTrajets(
            destination=destination,
            distance_destination_m=round(distance_destination),
            a_pied=distance_destination < DISTANCE_A_PIED,
            trajets=trajets,
        )

    def _point(self, arret_id: str) -> Point:
        a = self.arrets[arret_id]
        return (a["lat"], a["lng"])
