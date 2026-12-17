import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';

import '../models/arret.dart';
import '../models/ligne.dart';

// DONNÉES FICTIVES POUR LES TESTS.
// Les coordonnées sont approximatives et les lignes et tarifs sont inventés.
// À remplacer par les données relevées sur le terrain.

const List<Arret> arretsFictifs = [
  Arret(id: 'dantokpa', nom: 'Marché Dantokpa', position: LatLng(6.3725, 2.4317)),
  Arret(id: 'zongo', nom: 'Zongo', position: LatLng(6.3712, 2.4232)),
  Arret(id: 'etoile_rouge', nom: 'Étoile Rouge', position: LatLng(6.3790, 2.4130)),
  Arret(id: 'sainte_rita', nom: 'Sainte Rita', position: LatLng(6.3808, 2.4045)),
  Arret(id: 'vedoko', nom: 'Vèdoko', position: LatLng(6.3830, 2.3900)),
  Arret(id: 'agla', nom: 'Agla', position: LatLng(6.3920, 2.3700)),
  Arret(id: 'godomey', nom: 'Carrefour Godomey', position: LatLng(6.3990, 2.3350)),
  Arret(id: 'saint_michel', nom: 'Carrefour Saint-Michel', position: LatLng(6.3655, 2.4220)),
  Arret(id: 'jonquet', nom: 'Jonquet', position: LatLng(6.3600, 2.4150)),
  Arret(id: 'cadjehoun', nom: 'Cadjèhoun', position: LatLng(6.3570, 2.3870)),
  Arret(id: 'fidjrosse', nom: 'Fidjrossè', position: LatLng(6.3610, 2.3550)),
  Arret(id: 'ancien_pont', nom: 'Ancien Pont', position: LatLng(6.3630, 2.4400)),
  Arret(id: 'akpakpa', nom: 'Akpakpa PK3', position: LatLng(6.3660, 2.4600)),
];

const List<Ligne> lignesFictives = [
  Ligne(
    id: 'l1',
    numero: '1',
    couleur: Color(0xFF1E88E5),
    arretIds: ['dantokpa', 'zongo', 'etoile_rouge', 'sainte_rita', 'vedoko', 'agla', 'godomey'],
    tarif: 300,
  ),
  Ligne(
    id: 'l2',
    numero: '2',
    couleur: Color(0xFFE53935),
    arretIds: ['dantokpa', 'saint_michel', 'jonquet', 'cadjehoun', 'fidjrosse'],
    tarif: 250,
  ),
  Ligne(
    id: 'l3',
    numero: '3',
    couleur: Color(0xFF8E24AA),
    arretIds: ['dantokpa', 'ancien_pont', 'akpakpa'],
    tarif: 200,
  ),
];

/// Bus simulés : (identifiant, ligne, immatriculation, position de départ
/// exprimée en fraction du circuit aller-retour).
const List<(String, String, String, double)> busFictifs = [
  ('bus1', 'l1', 'AB 1234 RB', 0.05),
  ('bus2', 'l1', 'AB 5678 RB', 0.55),
  ('bus3', 'l2', 'BC 2468 RB', 0.20),
  ('bus4', 'l2', 'BC 1357 RB', 0.70),
  ('bus5', 'l3', 'CD 9876 RB', 0.40),
];
