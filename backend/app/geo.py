"""Calculs géographiques : distances et parcours aller-retour d'une ligne."""

from __future__ import annotations

import math
from dataclasses import dataclass
from enum import Enum

RAYON_TERRE = 6_371_000  # mètres

# Vitesse utilisée quand le bus est arrêté ou que sa vitesse est inconnue :
# environ 20 km/h, une moyenne réaliste en ville.
VITESSE_MOYENNE_BUS = 5.5  # m/s

# Vitesse de marche d'un piéton : environ 4,5 km/h.
VITESSE_MARCHE = 1.25  # m/s


class Sens(str, Enum):
    """Sens de circulation d'un bus sur sa ligne."""

    aller = "aller"  # du premier arrêt vers le dernier
    retour = "retour"  # du dernier arrêt vers le premier


Point = tuple[float, float]  # (latitude, longitude)


def distance(a: Point, b: Point) -> float:
    """Distance en mètres entre deux points GPS (formule de haversine)."""
    lat1, lng1 = map(math.radians, a)
    lat2, lng2 = map(math.radians, b)
    h = (
        math.sin((lat2 - lat1) / 2) ** 2
        + math.cos(lat1) * math.cos(lat2) * math.sin((lng2 - lng1) / 2) ** 2
    )
    return 2 * RAYON_TERRE * math.asin(math.sqrt(h))


def duree_trajet(metres: float, vitesse: float | None) -> int:
    """Temps en secondes pour parcourir `metres` à `vitesse` (m/s)."""
    v = vitesse if vitesse is not None and vitesse >= 1 else VITESSE_MOYENNE_BUS
    return round(metres / v)


@dataclass(frozen=True)
class Passage:
    """Prochain passage d'un bus à un arrêt."""

    distance: float  # mètres que le bus doit encore parcourir
    sens: Sens  # sens dans lequel il roulera en passant à l'arrêt


class Circuit:
    """Parcours complet d'une ligne en boucle : l'aller puis le retour.

    Pour une ligne A → B → C, le circuit est A → B → C → B → A.
    La position d'un bus sur le circuit est sa « progression » en mètres,
    comptée depuis A. Les arrêts sont reliés en ligne droite.
    """

    def __init__(self, arret_ids_aller: list[str], positions: dict[str, Point]):
        self.sequence = arret_ids_aller + arret_ids_aller[-2::-1]
        self.points = [positions[i] for i in self.sequence]
        self.cumul = [0.0]
        for a, b in zip(self.points, self.points[1:]):
            self.cumul.append(self.cumul[-1] + distance(a, b))
        self._nb_aller = len(arret_ids_aller)

    @property
    def longueur(self) -> float:
        """Longueur totale du circuit aller-retour, en mètres."""
        return self.cumul[-1]

    def normaliser(self, progression: float) -> float:
        """Ramène une progression quelconque dans l'intervalle [0, longueur[."""
        return progression % self.longueur if self.longueur else 0.0

    def point_a(self, progression: float) -> Point:
        """Position GPS correspondant à une progression sur le circuit."""
        p = self.normaliser(progression)
        for i in range(1, len(self.points)):
            if p <= self.cumul[i]:
                longueur_segment = self.cumul[i] - self.cumul[i - 1]
                t = (p - self.cumul[i - 1]) / longueur_segment if longueur_segment else 0.0
                (lat1, lng1), (lat2, lng2) = self.points[i - 1], self.points[i]
                return (lat1 + (lat2 - lat1) * t, lng1 + (lng2 - lng1) * t)
        return self.points[-1]

    def sens_a(self, progression: float) -> Sens:
        """Sens dans lequel roule un bus à cette progression."""
        p = self.normaliser(progression)
        return Sens.aller if p < self.cumul[self._nb_aller - 1] else Sens.retour

    def prochain_passage(
        self, arret_id: str, progression: float, sens: Sens | None = None
    ) -> Passage | None:
        """Prochain passage à `arret_id` d'un bus situé à `progression`.

        Si `sens` est donné, seuls les passages dans ce sens comptent.
        Renvoie None si l'arrêt n'est pas sur ce circuit.
        """
        p = self.normaliser(progression)
        meilleur: Passage | None = None
        # Le dernier élément de la séquence est le retour au premier arrêt,
        # déjà représenté par l'indice 0 : on l'ignore.
        for i, arret in enumerate(self.sequence[:-1]):
            if arret != arret_id:
                continue
            sens_ici = Sens.aller if i < self._nb_aller - 1 else Sens.retour
            if sens is not None and sens != sens_ici:
                continue
            d = self.normaliser(self.cumul[i] - p)
            if meilleur is None or d < meilleur.distance:
                meilleur = Passage(d, sens_ici)
        return meilleur

    def projeter(
        self,
        point: Point,
        progression_precedente: float | None = None,
        sens: Sens | None = None,
    ) -> float:
        """Progression sur le circuit correspondant à une position GPS.

        Le point est projeté sur chaque segment du circuit. L'aller et le
        retour empruntent les mêmes segments, donc pour savoir dans quel sens
        roule le bus :
        - si le chauffeur a indiqué son `sens`, on ne garde que ce sens ;
        - sinon, on garde la projection qui suit le mieux la progression
          précédente, en préférant un bus qui avance à un bus qui recule ;
        - sans aucune information, on suppose l'aller.
        """
        candidats: list[tuple[float, float]] = []  # (écart au tracé, progression)
        for i in range(1, len(self.points)):
            sens_segment = Sens.aller if i <= self._nb_aller - 1 else Sens.retour
            if sens is not None and sens != sens_segment:
                continue
            ecart, t = _projeter_sur_segment(point, self.points[i - 1], self.points[i])
            progression = self.cumul[i - 1] + t * (self.cumul[i] - self.cumul[i - 1])
            candidats.append((ecart, progression))

        ecart_min = min(e for e, _ in candidats)
        # Tolérance de 30 m pour l'imprécision du GPS.
        proches = [p for e, p in candidats if e <= ecart_min + 30]

        if progression_precedente is None:
            return self.normaliser(proches[0])

        precedente = self.normaliser(progression_precedente)

        def eloignement(p: float) -> float:
            en_avant = self.normaliser(p - precedente)
            en_arriere = self.longueur - en_avant
            # Reculer est permis (imprécision du GPS) mais compte double.
            return min(en_avant, 2 * en_arriere)

        return self.normaliser(min(proches, key=eloignement))


def _projeter_sur_segment(p: Point, a: Point, b: Point) -> tuple[float, float]:
    """Projette p sur le segment [a, b].

    Renvoie (distance en mètres entre p et le segment, position t entre 0 et 1).
    Utilise une projection plane locale, précise sur quelques kilomètres.
    """
    lat0 = math.radians(a[0])

    def plan(q: Point) -> tuple[float, float]:
        return (
            math.radians(q[1]) * math.cos(lat0) * RAYON_TERRE,
            math.radians(q[0]) * RAYON_TERRE,
        )

    (px, py), (ax, ay), (bx, by) = plan(p), plan(a), plan(b)
    dx, dy = bx - ax, by - ay
    longueur2 = dx * dx + dy * dy
    t = 0.0 if longueur2 == 0 else max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / longueur2))
    ecart = math.hypot(px - (ax + t * dx), py - (ay + t * dy))
    return ecart, t
