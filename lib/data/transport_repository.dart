import 'dart:async';

import 'package:latlong2/latlong.dart';

import '../models/arret.dart';
import '../models/bus.dart';
import '../models/ligne.dart';
import '../utils/circuit.dart';
import '../utils/format.dart';
import 'donnees_fictives.dart';

/// Un bus qui va passer à un arrêt, avec son temps d'attente.
class ProchainBus {
  final Bus bus;
  final Ligne ligne;
  final Sens sens;
  final double distance;
  final Duration attente;

  const ProchainBus({
    required this.bus,
    required this.ligne,
    required this.sens,
    required this.distance,
    required this.attente,
  });
}

/// Un trajet direct proposé au client.
class Trajet {
  final Ligne ligne;
  final Arret depart;
  final Arret arrivee;
  final Sens sens;

  /// Distance à pied entre le client et l'arrêt de départ, en mètres.
  final double marche;

  const Trajet({
    required this.ligne,
    required this.depart,
    required this.arrivee,
    required this.sens,
    required this.marche,
  });
}

/// Source unique des données de l'application : arrêts, lignes et bus.
///
/// Pour l'instant tout vient de [donnees_fictives.dart] et les bus sont
/// simulés. Quand Firebase sera branché, il suffira de remplir [arrets] et
/// [lignes] depuis Firestore et d'alimenter [busEnDirect] avec les positions
/// envoyées par l'application chauffeur : les écrans n'auront pas à changer.
class TransportRepository {
  TransportRepository._() {
    for (final ligne in lignes) {
      _circuits[ligne.id] = Circuit(ligne.arretIds, (id) => arret(id).position);
    }
    _demarrerSimulation();
  }

  static final TransportRepository instance = TransportRepository._();

  final List<Arret> arrets = arretsFictifs;
  final List<Ligne> lignes = lignesFictives;

  late final Map<String, Arret> _arretsParId = {for (final a in arrets) a.id: a};
  late final Map<String, Ligne> _lignesParId = {for (final l in lignes) l.id: l};
  final Map<String, Circuit> _circuits = {};

  Arret arret(String id) => _arretsParId[id]!;
  Ligne ligne(String id) => _lignesParId[id]!;
  Circuit circuit(String ligneId) => _circuits[ligneId]!;

  /// « Marché Dantokpa ⇄ Carrefour Godomey »
  String nomLigne(Ligne ligne) =>
      '${arret(ligne.premierArretId).nom} ⇄ ${arret(ligne.dernierArretId).nom}';

  /// Nom du terminus vers lequel roule un bus dans ce [sens].
  String direction(Ligne ligne, Sens sens) =>
      arret(sens == Sens.aller ? ligne.dernierArretId : ligne.premierArretId).nom;

  /// Lignes qui passent par cet arrêt.
  List<Ligne> lignesDesservant(String arretId) =>
      lignes.where((l) => l.arretIds.contains(arretId)).toList();

  /// Trajets directs (sans changement) pour aller de [position] à l'arrêt
  /// [destinationId], du plus court à pied au plus long.
  ///
  /// Pour chaque ligne qui dessert la destination, on choisit l'arrêt de
  /// cette ligne le plus proche du client.
  List<Trajet> trajetsVers(String destinationId, LatLng position) {
    final trajets = <Trajet>[];
    for (final ligne in lignesDesservant(destinationId)) {
      Arret? depart;
      var marche = double.infinity;
      for (final id in ligne.arretIds) {
        if (id == destinationId) continue;
        final d = distanceEntre(position, arret(id).position);
        if (d < marche) {
          marche = d;
          depart = arret(id);
        }
      }
      if (depart == null) continue;
      final sens = ligne.arretIds.indexOf(destinationId) > ligne.arretIds.indexOf(depart.id)
          ? Sens.aller
          : Sens.retour;
      trajets.add(Trajet(
        ligne: ligne,
        depart: depart,
        arrivee: arret(destinationId),
        sens: sens,
        marche: marche,
      ));
    }
    trajets.sort((a, b) => a.marche.compareTo(b.marche));
    return trajets;
  }

  // ---------------------------------------------------------------------------
  // Bus en temps réel
  // ---------------------------------------------------------------------------

  final StreamController<List<Bus>> _busController =
      StreamController<List<Bus>>.broadcast();
  List<Bus> _bus = [];

  /// Dernières positions connues des bus en service.
  List<Bus> get busActuels => _bus;

  /// Flux des positions des bus, mis à jour en continu.
  Stream<List<Bus>> get busEnDirect => _busController.stream;

  /// Bus qui vont passer à [arretId], du plus proche au plus éloigné.
  ///
  /// Si [ligneId] et [sens] sont donnés, seuls ces bus-là sont pris en compte.
  List<ProchainBus> prochainsBus(
    String arretId,
    List<Bus> bus, {
    String? ligneId,
    Sens? sens,
  }) {
    final resultats = <ProchainBus>[];
    for (final b in bus) {
      if (ligneId != null && b.ligneId != ligneId) continue;
      final passage = circuit(b.ligneId).prochainPassage(arretId, b.progression, sens: sens);
      if (passage == null) continue;
      resultats.add(ProchainBus(
        bus: b,
        ligne: ligne(b.ligneId),
        sens: passage.sens,
        distance: passage.distance,
        attente: dureeTrajet(passage.distance, b.vitesse),
      ));
    }
    resultats.sort((a, b) => a.attente.compareTo(b.attente));
    return resultats;
  }

  // ---------------------------------------------------------------------------
  // Simulation (à supprimer quand l'application chauffeur enverra les positions)
  // ---------------------------------------------------------------------------

  static const Duration _intervalleSimulation = Duration(seconds: 1);

  /// Vitesse des bus simulés : environ 25 km/h.
  static const double _vitesseSimulation = 7.0;

  void _demarrerSimulation() {
    _bus = [
      for (final (id, ligneId, immatriculation, fraction) in busFictifs)
        _busA(id, ligneId, immatriculation, circuit(ligneId).longueur * fraction),
    ];
    Timer.periodic(_intervalleSimulation, (_) {
      _bus = [
        for (final b in _bus)
          _busA(
            b.id,
            b.ligneId,
            b.immatriculation,
            b.progression + _vitesseSimulation * _intervalleSimulation.inSeconds,
          ),
      ];
      _busController.add(_bus);
    });
  }

  Bus _busA(String id, String ligneId, String immatriculation, double progression) {
    final c = circuit(ligneId);
    final p = c.normaliser(progression);
    return Bus(
      id: id,
      ligneId: ligneId,
      immatriculation: immatriculation,
      position: c.pointA(p),
      vitesse: _vitesseSimulation,
      progression: p,
    );
  }
}
