"""Connexion des chauffeurs.

Seuls les chauffeurs enregistrés par l'exploitant peuvent envoyer la position
d'un bus. Chaque chauffeur a un identifiant et un code personnel. Le code n'est
jamais stocké en clair : le fichier de données ne contient qu'une empreinte
(PBKDF2-SHA256 avec un sel propre à chaque chauffeur).

Quand un chauffeur se connecte, l'API lui remet un jeton à joindre à chaque
envoi de position. Les jetons sont gardés en mémoire : après un redémarrage de
l'API, le chauffeur se reconnecte simplement.

Les voyageurs, eux, n'ont jamais besoin de se connecter.
"""

from __future__ import annotations

import hashlib
import hmac
import secrets
from dataclasses import dataclass

ITERATIONS = 100_000


def empreinte(code: str, sel: str) -> str:
    """Empreinte d'un code, telle qu'elle est stockée dans le fichier de données."""
    return hashlib.pbkdf2_hmac("sha256", code.encode(), bytes.fromhex(sel), ITERATIONS).hex()


def nouveau_chauffeur(identifiant: str, nom: str, code: str) -> dict:
    """Entrée à ajouter dans la liste « chauffeurs » du fichier de données."""
    sel = secrets.token_hex(16)
    return {"identifiant": identifiant, "nom": nom, "sel": sel, "empreinte": empreinte(code, sel)}


@dataclass(frozen=True)
class Chauffeur:
    identifiant: str
    nom: str


class Chauffeurs:
    def __init__(self, liste: list[dict]):
        self._comptes = {c["identifiant"]: c for c in liste}
        self._sessions: dict[str, Chauffeur] = {}

    def connecter(self, identifiant: str, code: str) -> tuple[str, Chauffeur] | None:
        """Vérifie l'identifiant et le code. Renvoie un jeton, ou None s'ils sont faux."""
        compte = self._comptes.get(identifiant.strip().lower())
        if compte is None:
            return None
        if not hmac.compare_digest(empreinte(code.strip(), compte["sel"]), compte["empreinte"]):
            return None
        chauffeur = Chauffeur(compte["identifiant"], compte["nom"])
        jeton = secrets.token_urlsafe(32)
        self._sessions[jeton] = chauffeur
        return jeton, chauffeur

    def chauffeur_du_jeton(self, jeton: str) -> Chauffeur | None:
        return self._sessions.get(jeton)
