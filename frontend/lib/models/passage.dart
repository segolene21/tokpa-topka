import 'arret.dart';
import 'ligne.dart';

/// Un bus qui va passer à un arrêt, avec son temps d'attente.
class ProchainBus {
  final String busId;
  final String immatriculation;
  final String ligneId;
  final Sens sens;
  final String direction;

  /// Distance restante jusqu'à l'arrêt, en mètres.
  final int distance;
  final Duration attente;

  const ProchainBus({
    required this.busId,
    required this.immatriculation,
    required this.ligneId,
    required this.sens,
    required this.direction,
    required this.distance,
    required this.attente,
  });

  factory ProchainBus.fromJson(Map<String, dynamic> json) => ProchainBus(
    busId: json['bus_id'] as String,
    immatriculation: json['immatriculation'] as String,
    ligneId: json['ligne_id'] as String,
    sens: Sens.fromJson(json['sens'] as String),
    direction: json['direction'] as String,
    distance: json['distance_m'] as int,
    attente: Duration(seconds: json['attente_s'] as int),
  );
}

/// Un trajet direct proposé au client par l'API.
class Trajet {
  final String ligneId;
  final int tarif;
  final Arret depart;
  final Arret arrivee;
  final String direction;

  /// Distance et temps de marche jusqu'à l'arrêt de départ.
  final int marche;
  final Duration tempsMarche;

  /// Prochain bus à l'arrêt de départ, ou null si aucun n'est en service.
  final ProchainBus? prochainBus;

  const Trajet({
    required this.ligneId,
    required this.tarif,
    required this.depart,
    required this.arrivee,
    required this.direction,
    required this.marche,
    required this.tempsMarche,
    required this.prochainBus,
  });

  factory Trajet.fromJson(Map<String, dynamic> json) => Trajet(
    ligneId: json['ligne_id'] as String,
    tarif: json['tarif'] as int,
    depart: Arret.fromJson(json['depart'] as Map<String, dynamic>),
    arrivee: Arret.fromJson(json['arrivee'] as Map<String, dynamic>),
    direction: json['direction'] as String,
    marche: json['marche_m'] as int,
    tempsMarche: Duration(seconds: json['marche_s'] as int),
    prochainBus: json['prochain_bus'] == null
        ? null
        : ProchainBus.fromJson(json['prochain_bus'] as Map<String, dynamic>),
  );
}

/// Réponse de l'API à « comment aller à cet arrêt ? ».
class ReponseTrajets {
  final Arret destination;

  /// Distance à vol d'oiseau jusqu'à la destination, en mètres.
  final int distanceDestination;

  /// Vrai si la destination est assez proche pour y aller à pied.
  final bool aPied;
  final List<Trajet> trajets;

  const ReponseTrajets({
    required this.destination,
    required this.distanceDestination,
    required this.aPied,
    required this.trajets,
  });

  factory ReponseTrajets.fromJson(Map<String, dynamic> json) => ReponseTrajets(
    destination: Arret.fromJson(json['destination'] as Map<String, dynamic>),
    distanceDestination: json['distance_destination_m'] as int,
    aPied: json['a_pied'] as bool,
    trajets: [for (final t in json['trajets'] as List) Trajet.fromJson(t as Map<String, dynamic>)],
  );
}
