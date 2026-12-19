import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

/// Position du client, partagée par tous les écrans.
class LocalisationService {
  LocalisationService._();

  static final LocalisationService instance = LocalisationService._();

  /// Position utilisée tant que le GPS ne répond pas : le centre de Cotonou.
  static const LatLng positionParDefaut = LatLng(6.3655, 2.4220);

  /// Position actuelle du client, ou `null` si elle est inconnue.
  final ValueNotifier<LatLng?> position = ValueNotifier(null);

  /// Message à afficher quand la position ne peut pas être obtenue.
  final ValueNotifier<String?> erreur = ValueNotifier(null);

  /// Position connue, ou la position par défaut.
  LatLng get positionOuDefaut => position.value ?? positionParDefaut;

  /// Demande l'autorisation si besoin puis récupère la position GPS.
  Future<void> actualiser() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        erreur.value = 'La localisation est désactivée sur le téléphone.';
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        erreur.value = "Autorisez l'accès à la position pour voir les arrêts proches.";
        return;
      }
      final p = await Geolocator.getCurrentPosition();
      position.value = LatLng(p.latitude, p.longitude);
      erreur.value = null;
    } catch (_) {
      erreur.value = 'Position introuvable pour le moment.';
    }
  }
}
