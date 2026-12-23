"""Simulateur de bus : remplace l'application chauffeur pour les tests.

Chaque bus de `app/data/donnees.json` roule en aller-retour sur sa ligne et
envoie sa position GPS à l'API toutes les quelques secondes, exactement comme
le ferait le téléphone d'un chauffeur.

Comme un vrai chauffeur, le simulateur se connecte d'abord à l'API avec un
compte chauffeur (par défaut le compte de démonstration « chauffeur1 »).

Lancement (l'API doit déjà tourner) :
    python simulateur.py
    python simulateur.py --url http://192.168.1.20:8000 --intervalle 2
    python simulateur.py --identifiant chauffeur2 --code 146926

(On utilise 127.0.0.1 plutôt que localhost : sous Windows, localhost essaie
d'abord l'IPv6 et chaque envoi perd environ 2 secondes.)
"""

from __future__ import annotations

import argparse
import json
import time
import urllib.error
import urllib.request

from app.geo import Circuit
from app.reseau import FICHIER_DONNEES

# Vitesse des bus simulés : environ 25 km/h.
VITESSE = 7.0  # m/s

# Compte de démonstration utilisé par défaut (voir le README).
IDENTIFIANT_DEMO = "chauffeur1"
CODE_DEMO = "977209"


def poster(url: str, chemin: str, donnees: dict, jeton: str | None = None) -> dict:
    entetes = {"Content-Type": "application/json"}
    if jeton:
        entetes["Authorization"] = f"Bearer {jeton}"
    requete = urllib.request.Request(
        f"{url}{chemin}", data=json.dumps(donnees).encode(), headers=entetes, method="POST"
    )
    with urllib.request.urlopen(requete, timeout=5) as reponse:
        return json.loads(reponse.read())


def connecter(url: str, identifiant: str, code: str) -> str:
    """Se connecte comme chauffeur et renvoie le jeton."""
    return poster(url, "/chauffeurs/connexion", {"identifiant": identifiant, "code": code})["jeton"]


def envoyer(url: str, jeton: str, bus_id: str, lat: float, lng: float, sens: str) -> None:
    position = {"lat": lat, "lng": lng, "vitesse": VITESSE, "sens": sens}
    poster(url, f"/bus/{bus_id}/position", position, jeton)


def main() -> None:
    parser = argparse.ArgumentParser(description="Simule des bus qui envoient leur position à l'API.")
    parser.add_argument("--url", default="http://127.0.0.1:8000", help="Adresse de l'API")
    parser.add_argument("--intervalle", type=float, default=2.0, help="Secondes entre deux envois")
    parser.add_argument("--identifiant", default=IDENTIFIANT_DEMO, help="Identifiant du chauffeur")
    parser.add_argument("--code", default=CODE_DEMO, help="Code personnel du chauffeur")
    args = parser.parse_args()
    url = args.url.rstrip("/")

    donnees = json.loads(FICHIER_DONNEES.read_text(encoding="utf-8"))
    positions = {a["id"]: (a["lat"], a["lng"]) for a in donnees["arrets"]}
    circuits = {l["id"]: Circuit(l["arret_ids"], positions) for l in donnees["lignes"]}

    # Les bus d'une même ligne partent à des endroits différents du circuit.
    progressions: dict[str, float] = {}
    bus_par_ligne: dict[str, list[str]] = {}
    for b in donnees["bus"]:
        bus_par_ligne.setdefault(b["ligne_id"], []).append(b["id"])
    for ligne_id, ids in bus_par_ligne.items():
        for rang, bus_id in enumerate(ids):
            progressions[bus_id] = circuits[ligne_id].longueur * rang / len(ids)
    ligne_de = {b["id"]: b["ligne_id"] for b in donnees["bus"]}

    print(f"Simulation de {len(progressions)} bus vers {url} (Ctrl+C pour arrêter)")
    jeton: str | None = None
    while True:
        for bus_id, progression in progressions.items():
            circuit = circuits[ligne_de[bus_id]]
            lat, lng = circuit.point_a(progression)
            try:
                if jeton is None:
                    jeton = connecter(url, args.identifiant, args.code)
                    print(f"Connecté comme {args.identifiant}.")
                envoyer(url, jeton, bus_id, lat, lng, circuit.sens_a(progression).value)
            except urllib.error.HTTPError as erreur:
                if erreur.code == 401 and jeton is not None:
                    jeton = None  # l'API a redémarré : on se reconnecte
                    break
                if erreur.code == 401:
                    raise SystemExit("Identifiant ou code chauffeur incorrect.") from None
                print(f"L'API a refusé l'envoi ({erreur.code}). Nouvel essai dans {args.intervalle} s.")
                break
            except (urllib.error.URLError, OSError) as erreur:
                print(f"Impossible de joindre l'API ({erreur}). Nouvel essai dans {args.intervalle} s.")
                break
            progressions[bus_id] = progression + VITESSE * args.intervalle
        time.sleep(args.intervalle)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        print("\nSimulation arrêtée.")
