import 'package:latlong2/latlong.dart';

/// Un point d'arrêt où les bus s'arrêtent pour prendre des clients.
class Arret {
  final String id;
  final String nom;
  final LatLng position;

  /// Lignes qui passent par cet arrêt.
  final List<String> ligneIds;

  const Arret({
    required this.id,
    required this.nom,
    required this.position,
    this.ligneIds = const [],
  });

  factory Arret.fromJson(Map<String, dynamic> json) => Arret(
    id: json['id'] as String,
    nom: json['nom'] as String,
    position: LatLng((json['lat'] as num).toDouble(), (json['lng'] as num).toDouble()),
    ligneIds: List<String>.from(json['ligne_ids'] as List? ?? const []),
  );
}
