import 'package:latlong2/latlong.dart';

import 'ligne.dart';

/// Un bus en service, tel que l'API le renvoie.
class Bus {
  final String id;
  final String ligneId;
  final String immatriculation;

  /// Position GPS actuelle.
  final LatLng position;

  /// Sens dans lequel roule le bus et terminus vers lequel il va.
  final Sens sens;
  final String direction;

  const Bus({
    required this.id,
    required this.ligneId,
    required this.immatriculation,
    required this.position,
    required this.sens,
    required this.direction,
  });

  factory Bus.fromJson(Map<String, dynamic> json) => Bus(
    id: json['id'] as String,
    ligneId: json['ligne_id'] as String,
    immatriculation: json['immatriculation'] as String,
    position: LatLng((json['lat'] as num).toDouble(), (json['lng'] as num).toDouble()),
    sens: Sens.fromJson(json['sens'] as String),
    direction: json['direction'] as String,
  );
}
