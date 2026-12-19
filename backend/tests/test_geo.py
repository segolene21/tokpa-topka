import pytest

from app.geo import Circuit, Sens, distance, duree_trajet

# Trois arrêts alignés : A → B → C.
POSITIONS = {"A": (6.36, 2.40), "B": (6.36, 2.41), "C": (6.36, 2.42)}
CIRCUIT = Circuit(["A", "B", "C"], POSITIONS)
AB = distance(POSITIONS["A"], POSITIONS["B"])


def test_le_circuit_fait_l_aller_puis_le_retour():
    assert CIRCUIT.sequence == ["A", "B", "C", "B", "A"]
    assert CIRCUIT.longueur == pytest.approx(4 * AB, abs=1)


def test_le_sens_depend_de_la_progression():
    assert CIRCUIT.sens_a(AB) == Sens.aller
    assert CIRCUIT.sens_a(3 * AB) == Sens.retour


def test_un_bus_au_depart_atteint_b_apres_ab():
    passage = CIRCUIT.prochain_passage("B", 0)
    assert passage.distance == pytest.approx(AB, abs=1)
    assert passage.sens == Sens.aller


def test_un_bus_deja_passe_a_b_y_repasse_au_retour():
    passage = CIRCUIT.prochain_passage("B", 1.5 * AB)
    assert passage.distance == pytest.approx(1.5 * AB, abs=1)
    assert passage.sens == Sens.retour


def test_filtrer_par_sens():
    passage = CIRCUIT.prochain_passage("B", 1.5 * AB, Sens.aller)
    assert passage.distance == pytest.approx(3.5 * AB, abs=1)


def test_arret_absent():
    assert CIRCUIT.prochain_passage("Z", 0) is None


def test_point_a_interpole():
    lat, lng = CIRCUIT.point_a(AB / 2)
    assert lng == pytest.approx(2.405, abs=1e-4)


def test_projeter_sans_historique_suppose_l_aller():
    assert CIRCUIT.projeter((6.36, 2.405)) == pytest.approx(AB / 2, abs=5)


def test_projeter_garde_le_sens_du_retour():
    # Le bus était au retour juste avant (après C) : il reste au retour.
    progression = CIRCUIT.projeter((6.36, 2.405), progression_precedente=3.4 * AB)
    assert progression == pytest.approx(3.5 * AB, abs=5)
    assert CIRCUIT.sens_a(progression) == Sens.retour


def test_duree_trajet_utilise_la_vitesse_moyenne_si_arrete():
    assert duree_trajet(550, 0) == 100
    assert duree_trajet(700, 7) == 100


def test_projeter_prefere_avancer_au_depart():
    # Juste après A à l'aller : le point est aussi sur le dernier segment (retour B → A).
    progression = CIRCUIT.projeter((6.36, 2.4001), progression_precedente=0)
    assert CIRCUIT.sens_a(progression) == Sens.aller


def test_projeter_respecte_le_sens_du_chauffeur():
    progression = CIRCUIT.projeter((6.36, 2.405), sens=Sens.retour)
    assert progression == pytest.approx(3.5 * AB, abs=5)
