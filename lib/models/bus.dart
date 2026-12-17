import 'package:latlong2/latlong.dart';

/// Un bus en service, tel qu'il est envoyé par l'application chauffeur.
class Bus {
  final String id;
  final String ligneId;
  final String immatriculation;

  /// Position GPS actuelle.
  final LatLng position;

  /// Vitesse actuelle en mètres par seconde.
  final double vitesse;

  /// Distance parcourue depuis le premier arrêt sur le circuit aller-retour,
  /// en mètres. Sert à calculer le temps d'arrivée aux arrêts.
  final double progression;

  const Bus({
    required this.id,
    required this.ligneId,
    required this.immatriculation,
    required this.position,
    required this.vitesse,
    required this.progression,
  });
}
