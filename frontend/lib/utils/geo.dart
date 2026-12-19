import 'package:latlong2/latlong.dart';

const Distance _distance = Distance();

/// Distance en mètres entre deux points GPS.
double distanceEntre(LatLng a, LatLng b) => _distance(a, b).toDouble();
