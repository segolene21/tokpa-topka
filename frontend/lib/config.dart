import 'package:flutter/foundation.dart';

/// Adresse de l'API, que l'on peut imposer au lancement :
///   flutter run --dart-define=API_URL=http://192.168.1.20:8000
const String _urlImposee = String.fromEnvironment('API_URL');

/// Adresse de l'API utilisée par l'application.
///
/// Par défaut :
/// - émulateur Android : 10.0.2.2 désigne le PC qui fait tourner l'émulateur ;
/// - navigateur, Windows, iOS (simulateur) : 127.0.0.1, le PC lui-même.
/// Sur un vrai téléphone, il faut imposer l'adresse IP du PC avec API_URL.
String get urlApi {
  if (_urlImposee.isNotEmpty) return _urlImposee;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8000';
  }
  return 'http://127.0.0.1:8000';
}

/// Fréquence de mise à jour des bus et des temps d'attente.
const Duration intervalleActualisation = Duration(seconds: 3);
