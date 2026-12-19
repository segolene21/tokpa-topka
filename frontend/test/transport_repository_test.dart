import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:tokpa_tokpa/data/transport_repository.dart';
import 'package:tokpa_tokpa/models/ligne.dart';
import 'package:tokpa_tokpa/services/api_client.dart';

// Réponses au même format que l'API FastAPI du dossier backend/.
const _arrets = [
  {'id': 'dantokpa', 'nom': 'Marché Dantokpa', 'lat': 6.3725, 'lng': 2.4317, 'ligne_ids': ['l3']},
  {'id': 'akpakpa', 'nom': 'Akpakpa PK3', 'lat': 6.366, 'lng': 2.46, 'ligne_ids': ['l3']},
];
const _lignes = [
  {
    'id': 'l3',
    'numero': '3',
    'nom': 'Marché Dantokpa ⇄ Akpakpa PK3',
    'couleur': '#8E24AA',
    'tarif': 200,
    'arret_ids': ['dantokpa', 'akpakpa'],
  },
];
const _bus = [
  {
    'id': 'bus5',
    'ligne_id': 'l3',
    'immatriculation': 'CD 9876 RB',
    'lat': 6.37,
    'lng': 2.44,
    'vitesse': 7.0,
    'sens': 'aller',
    'direction': 'Akpakpa PK3',
    'progression': 1200.0,
    'derniere_maj': '2026-12-19T10:00:00Z',
  },
];
const _prochain = {
  'bus_id': 'bus5',
  'immatriculation': 'CD 9876 RB',
  'ligne_id': 'l3',
  'ligne_numero': '3',
  'sens': 'aller',
  'direction': 'Akpakpa PK3',
  'distance_m': 2100,
  'attente_s': 300,
};

TransportRepository _repo(List<Uri> appels) {
  final client = MockClient((requete) async {
    appels.add(requete.url);
    final Object corps = switch (requete.url.path) {
      '/arrets' => _arrets,
      '/lignes' => _lignes,
      '/bus' => _bus,
      '/arrets/akpakpa/prochains-bus' => [_prochain],
      '/trajets' => {
          'destination': _arrets[1],
          'distance_destination_m': 3200,
          'a_pied': false,
          'trajets': [
            {
              'ligne_id': 'l3',
              'ligne_numero': '3',
              'tarif': 200,
              'depart': _arrets[0],
              'arrivee': _arrets[1],
              'sens': 'aller',
              'direction': 'Akpakpa PK3',
              'marche_m': 150,
              'marche_s': 120,
              'prochain_bus': _prochain,
            },
          ],
        },
      _ => {'detail': 'Arrêt inconnu : x'},
    };
    final code = requete.url.path.contains('inconnu') ? 404 : 200;
    return http.Response.bytes(utf8.encode(jsonEncode(corps)), code);
  });
  return TransportRepository(
    api: ApiClient('http://api.test', client: client),
    intervalle: const Duration(milliseconds: 10),
  );
}

void main() {
  test('charge les arrêts et les lignes', () async {
    final repo = _repo([]);
    await repo.charger();
    expect(repo.arrets.map((a) => a.nom), ['Marché Dantokpa', 'Akpakpa PK3']);
    final ligne = repo.ligne('l3');
    expect(ligne.tarif, 200);
    expect(ligne.couleur.toARGB32(), 0xFF8E24AA);
    expect(repo.lignesDesservant('akpakpa').single.numero, '3');
  });

  test('reçoit la position des bus', () async {
    final repo = _repo([]);
    final bus = await repo.busEnDirect.first;
    expect(bus.single.immatriculation, 'CD 9876 RB');
    expect(bus.single.position, const LatLng(6.37, 2.44));
    expect(bus.single.sens, Sens.aller);
  });

  test('demande les prochains bus avec les bons filtres', () async {
    final appels = <Uri>[];
    final repo = _repo(appels);
    final prochains = await repo.prochainsBus('akpakpa', ligneId: 'l3', sens: Sens.aller).first;
    expect(prochains.single.attente, const Duration(minutes: 5));
    expect(prochains.single.distance, 2100);
    expect(appels.last.queryParameters, {'ligne': 'l3', 'sens': 'aller'});
  });

  test('demande les trajets depuis la position du client', () async {
    final appels = <Uri>[];
    final repo = _repo(appels);
    final reponse = await repo.trajetsVers('akpakpa', const LatLng(6.37, 2.43)).first;
    expect(reponse.aPied, isFalse);
    final trajet = reponse.trajets.single;
    expect(trajet.depart.nom, 'Marché Dantokpa');
    expect(trajet.prochainBus!.attente, const Duration(minutes: 5));
    expect(appels.last.queryParameters, {'destination': 'akpakpa', 'lat': '6.37', 'lng': '2.43'});
  });

  test('transmet un message lisible quand l\'API refuse', () async {
    final api = ApiClient(
      'http://api.test',
      client: MockClient(
        (_) async => http.Response.bytes(utf8.encode('{"detail": "Arrêt inconnu : x"}'), 404),
      ),
    );
    expect(
      () => api.get('/arrets/x'),
      throwsA(isA<ErreurApi>().having((e) => e.message, 'message', contains('Arrêt inconnu'))),
    );
  });

  test('signale un serveur injoignable', () async {
    final api = ApiClient(
      'http://api.test',
      client: MockClient((_) async => throw http.ClientException('connexion refusée')),
    );
    expect(
      () => api.get('/arrets'),
      throwsA(isA<ErreurApi>().having((e) => e.message, 'message', contains('joindre'))),
    );
  });
}
