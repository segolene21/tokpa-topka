import 'package:material_ui/material_ui.dart';

/// Une ligne de bus : une suite d'arrêts parcourue en aller-retour.
class Ligne {
  final String id;

  /// Numéro affiché au client, par exemple "1".
  final String numero;

  /// Couleur de la ligne sur la carte.
  final Color couleur;

  /// Identifiants des arrêts, dans l'ordre de l'aller.
  final List<String> arretIds;

  /// Prix d'un trajet sur cette ligne, en FCFA.
  final int tarif;

  const Ligne({
    required this.id,
    required this.numero,
    required this.couleur,
    required this.arretIds,
    required this.tarif,
  });

  String get premierArretId => arretIds.first;
  String get dernierArretId => arretIds.last;
}

/// Sens de circulation d'un bus sur sa ligne.
enum Sens {
  /// Du premier arrêt vers le dernier.
  aller,

  /// Du dernier arrêt vers le premier.
  retour,
}
