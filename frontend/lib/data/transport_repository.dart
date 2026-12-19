import 'dart:async';

import 'package:latlong2/latlong.dart';

import '../config.dart';
import '../models/arret.dart';
import '../models/bus.dart';
import '../models/ligne.dart';
import '../models/passage.dart';
import '../services/api_client.dart';

/// Source unique des données de l'application : tout vient de l'API.
///
/// Les arrêts et les lignes sont chargés une fois au démarrage ([charger]).
/// Les bus et les temps d'attente sont redemandés à l'API toutes les
/// [intervalleActualisation] tant qu'un écran les affiche.
class TransportRepository {
  TransportRepository({ApiClient? api, this.intervalle = intervalleActualisation})
    : _api = api ?? ApiClient(urlApi);

  static final TransportRepository instance = TransportRepository();

  final ApiClient _api;
  final Duration intervalle;

  List<Arret> arrets = const [];
  List<Ligne> lignes = const [];
  Map<String, Arret> _arretsParId = const {};
  Map<String, Ligne> _lignesParId = const {};

  /// Adresse de l'API, affichée en cas de problème de connexion.
  String get urlDeBase => _api.urlDeBase;

  /// Charge les arrêts et les lignes. À appeler avant d'afficher les écrans.
  Future<void> charger() async {
    final reponses = await Future.wait([_api.get('/arrets'), _api.get('/lignes')]);
    arrets = [for (final a in reponses[0] as List) Arret.fromJson(a as Map<String, dynamic>)];
    lignes = [for (final l in reponses[1] as List) Ligne.fromJson(l as Map<String, dynamic>)];
    _arretsParId = {for (final a in arrets) a.id: a};
    _lignesParId = {for (final l in lignes) l.id: l};
  }

  Arret arret(String id) => _arretsParId[id]!;
  Ligne ligne(String id) => _lignesParId[id]!;

  /// « Marché Dantokpa ⇄ Carrefour Godomey »
  String nomLigne(Ligne ligne) => ligne.nom;

  /// Lignes qui passent par cet arrêt.
  List<Ligne> lignesDesservant(String arretId) => [
    for (final id in arret(arretId).ligneIds) ligne(id),
  ];

  // ---------------------------------------------------------------------------
  // Bus en temps réel : GET /bus
  // ---------------------------------------------------------------------------

  List<Bus> _bus = const [];
  Timer? _minuteurBus;
  late final StreamController<List<Bus>> _busController = StreamController.broadcast(
    onListen: () {
      _actualiserBus();
      _minuteurBus = Timer.periodic(intervalle, (_) => _actualiserBus());
    },
    onCancel: () => _minuteurBus?.cancel(),
  );

  /// Dernières positions connues des bus en service.
  List<Bus> get busActuels => _bus;

  /// Positions des bus, mises à jour tant que quelqu'un écoute.
  Stream<List<Bus>> get busEnDirect => _busController.stream;

  Future<void> _actualiserBus() async {
    try {
      final json = await _api.get('/bus') as List;
      _bus = [for (final b in json) Bus.fromJson(b as Map<String, dynamic>)];
      _busController.add(_bus);
    } catch (erreur) {
      _busController.addError(erreur);
    }
  }

  // ---------------------------------------------------------------------------
  // Temps d'attente et trajets
  // ---------------------------------------------------------------------------

  /// Prochains bus à un arrêt : GET /arrets/{id}/prochains-bus, actualisé en continu.
  Stream<List<ProchainBus>> prochainsBus(String arretId, {String? ligneId, Sens? sens}) {
    return _sonder(() async {
      final json = await _api.get('/arrets/$arretId/prochains-bus', {
        'ligne': ?ligneId,
        if (sens != null) 'sens': sens.name,
      }) as List;
      return [for (final p in json) ProchainBus.fromJson(p as Map<String, dynamic>)];
    });
  }

  /// Trajets vers une destination : GET /trajets, actualisé en continu
  /// (le prochain bus change à chaque instant).
  Stream<ReponseTrajets> trajetsVers(String destinationId, LatLng position) {
    return _sonder(() async {
      final json = await _api.get('/trajets', {
        'destination': destinationId,
        'lat': position.latitude.toString(),
        'lng': position.longitude.toString(),
      });
      return ReponseTrajets.fromJson(json as Map<String, dynamic>);
    });
  }

  /// Appelle [requete] tout de suite puis toutes les [intervalle],
  /// tant que le flux est écouté.
  Stream<T> _sonder<T>(Future<T> Function() requete) {
    Timer? minuteur;
    late final StreamController<T> controller;
    Future<void> appeler() async {
      try {
        final resultat = await requete();
        if (!controller.isClosed) controller.add(resultat);
      } catch (erreur) {
        if (!controller.isClosed) controller.addError(erreur);
      }
    }

    controller = StreamController<T>(
      onListen: () {
        appeler();
        minuteur = Timer.periodic(intervalle, (_) => appeler());
      },
      onCancel: () {
        minuteur?.cancel();
        controller.close();
      },
    );
    return controller.stream;
  }
}
