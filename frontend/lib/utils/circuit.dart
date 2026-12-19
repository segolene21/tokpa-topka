import 'package:latlong2/latlong.dart';

import '../models/ligne.dart';

const Distance _distance = Distance();

/// Distance en mètres entre deux points GPS.
double distanceEntre(LatLng a, LatLng b) => _distance(a, b).toDouble();

/// Passage prévu d'un bus à un arrêt.
class PassagePrevu {
  /// Distance que le bus doit encore parcourir pour atteindre l'arrêt, en mètres.
  final double distance;

  /// Sens dans lequel le bus roulera en passant à l'arrêt.
  final Sens sens;

  const PassagePrevu(this.distance, this.sens);
}

/// Parcours complet d'une ligne en boucle : l'aller puis le retour.
///
/// Pour une ligne A → B → C, le circuit est A → B → C → B → A.
/// La position d'un bus sur le circuit est sa « progression » en mètres,
/// comptée depuis A. Pour l'instant les arrêts sont reliés en ligne droite ;
/// on pourra plus tard suivre les vraies routes (par exemple avec OSRM).
class Circuit {
  /// Identifiants des arrêts dans l'ordre du circuit (aller puis retour).
  final List<String> sequence;

  /// Points GPS correspondant à [sequence].
  final List<LatLng> points;

  /// Distance cumulée depuis le début du circuit pour chaque point, en mètres.
  final List<double> cumul;

  /// Nombre d'arrêts sur l'aller.
  final int _nbArretsAller;

  Circuit._(this.sequence, this.points, this.cumul, this._nbArretsAller);

  factory Circuit(List<String> arretIdsAller, LatLng Function(String) positionDe) {
    final sequence = [
      ...arretIdsAller,
      ...arretIdsAller.reversed.skip(1),
    ];
    final points = sequence.map(positionDe).toList();
    final cumul = <double>[0];
    for (var i = 1; i < points.length; i++) {
      cumul.add(cumul.last + distanceEntre(points[i - 1], points[i]));
    }
    return Circuit._(sequence, points, cumul, arretIdsAller.length);
  }

  /// Longueur totale du circuit aller-retour, en mètres.
  double get longueur => cumul.last;

  /// Ramène une progression quelconque dans l'intervalle [0, longueur[.
  double normaliser(double progression) {
    if (longueur == 0) return 0;
    final p = progression % longueur;
    return p < 0 ? p + longueur : p;
  }

  /// Position GPS correspondant à une progression sur le circuit.
  LatLng pointA(double progression) {
    final p = normaliser(progression);
    for (var i = 1; i < points.length; i++) {
      if (p <= cumul[i]) {
        final longueurSegment = cumul[i] - cumul[i - 1];
        final t = longueurSegment == 0 ? 0.0 : (p - cumul[i - 1]) / longueurSegment;
        final a = points[i - 1];
        final b = points[i];
        return LatLng(
          a.latitude + (b.latitude - a.latitude) * t,
          a.longitude + (b.longitude - a.longitude) * t,
        );
      }
    }
    return points.last;
  }

  /// Sens dans lequel roule un bus à cette progression.
  Sens sensA(double progression) {
    final p = normaliser(progression);
    return p < cumul[_nbArretsAller - 1] ? Sens.aller : Sens.retour;
  }

  /// Prochain passage à [arretId] d'un bus situé à [progression].
  ///
  /// Si [sens] est donné, seuls les passages dans ce sens sont pris en compte.
  /// Renvoie `null` si l'arrêt n'est pas sur ce circuit.
  PassagePrevu? prochainPassage(String arretId, double progression, {Sens? sens}) {
    final p = normaliser(progression);
    PassagePrevu? meilleur;
    // Le dernier élément de la séquence est le retour au premier arrêt,
    // déjà représenté par l'indice 0 : on l'ignore.
    for (var i = 0; i < sequence.length - 1; i++) {
      if (sequence[i] != arretId) continue;
      final sensIci = i < _nbArretsAller - 1 ? Sens.aller : Sens.retour;
      if (sens != null && sens != sensIci) continue;
      final distance = normaliser(cumul[i] - p);
      if (meilleur == null || distance < meilleur.distance) {
        meilleur = PassagePrevu(distance, sensIci);
      }
    }
    return meilleur;
  }
}
