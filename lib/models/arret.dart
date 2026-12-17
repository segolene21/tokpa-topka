import 'package:latlong2/latlong.dart';

/// Un point d'arrêt où les bus s'arrêtent pour prendre des clients.
class Arret {
  final String id;
  final String nom;
  final LatLng position;

  const Arret({required this.id, required this.nom, required this.position});
}
