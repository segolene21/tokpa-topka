import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// Erreur lors d'un appel à l'API, avec un message lisible par le client.
class ErreurApi implements Exception {
  final String message;
  const ErreurApi(this.message);

  @override
  String toString() => message;
}

/// Appels HTTP vers l'API Tokpa-Tokpa.
class ApiClient {
  ApiClient(this.urlDeBase, {http.Client? client}) : _client = client ?? http.Client();

  final String urlDeBase;
  final http.Client _client;

  static const Duration _delaiMax = Duration(seconds: 8);

  /// Envoie une requête GET et renvoie le JSON décodé.
  Future<dynamic> get(String chemin, [Map<String, String>? parametres]) async {
    final uri = Uri.parse('$urlDeBase$chemin').replace(queryParameters: parametres);
    final http.Response reponse;
    try {
      reponse = await _client.get(uri).timeout(_delaiMax);
    } on TimeoutException {
      throw const ErreurApi('Le serveur ne répond pas.');
    } catch (_) {
      throw ErreurApi('Impossible de joindre le serveur ($urlDeBase).');
    }
    final corps = utf8.decode(reponse.bodyBytes, allowMalformed: true);
    if (reponse.statusCode != 200) {
      var detail = 'erreur ${reponse.statusCode}';
      try {
        detail = (jsonDecode(corps) as Map<String, dynamic>)['detail'].toString();
      } catch (_) {}
      throw ErreurApi('Le serveur a refusé la demande : $detail');
    }
    try {
      return jsonDecode(corps);
    } on FormatException {
      throw const ErreurApi('Réponse du serveur illisible.');
    }
  }
}
