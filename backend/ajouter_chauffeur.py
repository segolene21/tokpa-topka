"""Enregistre un nouveau chauffeur dans `app/data/donnees.json`.

C'est l'exploitant qui enregistre ses chauffeurs : il choisit un identifiant,
le script crée un code personnel à 6 chiffres et ne garde dans le fichier
qu'une empreinte du code (jamais le code en clair). L'exploitant donne ensuite
l'identifiant et le code au chauffeur.

Utilisation :
    python ajouter_chauffeur.py chauffeur7 "Nom du chauffeur"

Relancer l'API ensuite pour qu'elle prenne en compte le nouveau chauffeur.
"""

from __future__ import annotations

import argparse
import json
import secrets

from app.chauffeurs import nouveau_chauffeur
from app.reseau import FICHIER_DONNEES


def main() -> None:
    parser = argparse.ArgumentParser(description="Enregistre un nouveau chauffeur.")
    parser.add_argument("identifiant", help="Identifiant du chauffeur, sans espace (ex. chauffeur7)")
    parser.add_argument("nom", help="Nom affiché du chauffeur")
    args = parser.parse_args()

    identifiant = args.identifiant.strip().lower()
    if not identifiant or " " in identifiant:
        parser.error("l'identifiant ne doit pas contenir d'espace")

    donnees = json.loads(FICHIER_DONNEES.read_text(encoding="utf-8"))
    chauffeurs = donnees.setdefault("chauffeurs", [])
    if any(c["identifiant"] == identifiant for c in chauffeurs):
        parser.error(f"le chauffeur « {identifiant} » existe déjà")

    code = f"{secrets.randbelow(10**6):06d}"
    chauffeurs.append(nouveau_chauffeur(identifiant, args.nom.strip(), code))
    FICHIER_DONNEES.write_text(
        json.dumps(donnees, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    print(f"Chauffeur « {identifiant} » enregistré.")
    print(f"Code personnel à lui remettre : {code}")
    print("Ce code n'est affiché qu'une seule fois. Relancez l'API pour l'activer.")


if __name__ == "__main__":
    main()
