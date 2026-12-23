from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from app import main
from app.reseau import Reseau

DONNEES_TEST = Path(__file__).parent / "donnees_test.json"


@pytest.fixture
def anonyme(monkeypatch):
    # Un réseau neuf pour chaque test : aucune position de bus enregistrée.
    monkeypatch.setattr(main, "reseau", Reseau(DONNEES_TEST))
    return TestClient(main.app)


@pytest.fixture
def client(anonyme):
    # Un client connecté avec le compte chauffeur du jeu de test.
    reponse = anonyme.post("/chauffeurs/connexion", json={"identifiant": "test", "code": "123456"})
    assert reponse.status_code == 200, reponse.text
    anonyme.headers["Authorization"] = f"Bearer {reponse.json()['jeton']}"
    return anonyme


def placer_bus(client, bus_id, lat, lng, vitesse=7.0):
    reponse = client.post(f"/bus/{bus_id}/position", json={"lat": lat, "lng": lng, "vitesse": vitesse})
    assert reponse.status_code == 200, reponse.text
    return reponse.json()


def test_liste_des_arrets(client):
    arrets = client.get("/arrets").json()
    dantokpa = next(a for a in arrets if a["id"] == "dantokpa")
    assert dantokpa["nom"] == "Marché Dantokpa"
    assert set(dantokpa["ligne_ids"]) == {"l1", "l2", "l3"}


def test_arret_inconnu(client):
    reponse = client.get("/arrets/nulle_part")
    assert reponse.status_code == 404
    assert "inconnu" in reponse.json()["detail"]


def test_lignes_et_tarifs(client):
    lignes = client.get("/lignes").json()
    assert [(l["numero"], l["tarif"]) for l in lignes] == [("1", 300), ("2", 250), ("3", 200)]
    assert lignes[0]["nom"] == "Marché Dantokpa ⇄ Carrefour Godomey"


def test_detail_ligne(client):
    ligne = client.get("/lignes/l3").json()
    assert [a["id"] for a in ligne["arrets"]] == ["dantokpa", "ancien_pont", "akpakpa"]


def test_aucun_bus_au_demarrage(client):
    assert client.get("/bus").json() == []


def test_envoyer_une_position(client):
    # Bus 5 (ligne 3) placé sur l'Ancien Pont.
    bus = placer_bus(client, "bus5", 6.3630, 2.4400)
    assert bus["ligne_id"] == "l3"
    assert bus["sens"] == "aller"
    assert bus["direction"] == "Akpakpa PK3"
    assert [b["id"] for b in client.get("/bus").json()] == ["bus5"]


def test_position_bus_inconnu(client):
    reponse = client.post("/bus/bus99/position", json={"lat": 6.36, "lng": 2.42})
    assert reponse.status_code == 404


def test_position_invalide(client):
    reponse = client.post("/bus/bus1/position", json={"lat": 200, "lng": 2.42})
    assert reponse.status_code == 422


def test_vitesse_calculee_si_absente(client):
    placer_bus(client, "bus5", 6.3725, 2.4317, vitesse=None)
    bus = placer_bus(client, "bus5", 6.3700, 2.4350, vitesse=None)
    assert bus["vitesse"] > 0


def test_prochains_bus(client):
    # Bus 5 à Dantokpa, au départ de la ligne 3 : il arrive à Akpakpa après l'Ancien Pont.
    placer_bus(client, "bus5", 6.3725, 2.4317)
    prochains = client.get("/arrets/akpakpa/prochains-bus").json()
    assert len(prochains) == 1
    p = prochains[0]
    assert p["bus_id"] == "bus5"
    assert p["direction"] == "Marché Dantokpa"  # au terminus, il repart dans l'autre sens
    assert p["distance_m"] > 3000
    assert abs(p["attente_s"] - p["distance_m"] / 7) <= 1


def test_prochains_bus_filtre_par_ligne(client):
    placer_bus(client, "bus5", 6.3725, 2.4317)
    assert client.get("/arrets/dantokpa/prochains-bus?ligne=l1").json() == []


def test_trajet_vers_godomey(client):
    placer_bus(client, "bus1", 6.3725, 2.4317)  # au départ de la ligne 1
    # Client à Zongo, il veut aller à Godomey.
    reponse = client.get("/trajets", params={"destination": "godomey", "lat": 6.3712, "lng": 2.4232}).json()
    assert reponse["a_pied"] is False
    [trajet] = reponse["trajets"]
    assert trajet["ligne_numero"] == "1"
    assert trajet["tarif"] == 300
    assert trajet["depart"]["id"] == "zongo"
    assert trajet["sens"] == "aller"
    assert trajet["direction"] == "Carrefour Godomey"
    assert trajet["prochain_bus"]["bus_id"] == "bus1"


def test_trajet_a_pied_si_tout_pres(client):
    reponse = client.get("/trajets", params={"destination": "zongo", "lat": 6.3712, "lng": 2.4235}).json()
    assert reponse["a_pied"] is True


def test_bus_qui_part_du_terminus_reste_a_l_aller(client):
    placer_bus(client, "bus1", 6.3725, 2.4317)
    bus = placer_bus(client, "bus1", 6.37249, 2.43160)  # quelques mètres vers Zongo
    assert bus["sens"] == "aller"


def test_sens_envoye_par_le_chauffeur(client):
    # Bus 1 sur l'Étoile Rouge, déclaré au retour vers Dantokpa.
    reponse = client.post("/bus/bus1/position", json={"lat": 6.3790, "lng": 2.4130, "sens": "retour"})
    assert reponse.json()["direction"] == "Marché Dantokpa"


def test_flotte(client):
    flotte = client.get("/flotte").json()
    assert len(flotte) == 5
    assert flotte[0] == {"id": "bus1", "ligne_id": "l1", "immatriculation": "AB 1234 RB"}


# ----------------------------------------------------------------------
# Connexion des chauffeurs
# ----------------------------------------------------------------------


def test_connexion_chauffeur(anonyme):
    reponse = anonyme.post("/chauffeurs/connexion", json={"identifiant": "test", "code": "123456"})
    assert reponse.status_code == 200
    corps = reponse.json()
    assert corps["nom"] == "Chauffeur de test"
    assert len(corps["jeton"]) > 20


def test_connexion_code_faux(anonyme):
    reponse = anonyme.post("/chauffeurs/connexion", json={"identifiant": "test", "code": "000000"})
    assert reponse.status_code == 401


def test_connexion_identifiant_inconnu(anonyme):
    reponse = anonyme.post("/chauffeurs/connexion", json={"identifiant": "personne", "code": "123456"})
    assert reponse.status_code == 401


def test_position_refusee_sans_connexion(anonyme):
    reponse = anonyme.post("/bus/bus1/position", json={"lat": 6.3725, "lng": 2.4317})
    assert reponse.status_code == 401
    assert anonyme.get("/bus").json() == []


def test_position_refusee_avec_faux_jeton(anonyme):
    reponse = anonyme.post(
        "/bus/bus1/position",
        json={"lat": 6.3725, "lng": 2.4317},
        headers={"Authorization": "Bearer jeton-invente"},
    )
    assert reponse.status_code == 401


def test_voyageur_sans_connexion(anonyme):
    # Les voyageurs consultent tout sans jamais se connecter.
    for chemin in ["/arrets", "/lignes", "/bus", "/flotte", "/arrets/zongo/prochains-bus"]:
        assert anonyme.get(chemin).status_code == 200, chemin


def test_code_jamais_stocke_en_clair():
    texte = (Path(__file__).parent / "donnees_test.json").read_text(encoding="utf-8")
    assert "123456" not in texte
