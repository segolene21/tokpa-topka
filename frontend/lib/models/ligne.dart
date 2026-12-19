import 'package:material_ui/material_ui.dart';

/// Une ligne de bus : une suite d'arrêts parcourue en aller-retour.
class Ligne {
  final String id;

  /// Numéro affiché au client, par exemple "1".
  final String numero;

  /// Nom complet, par exemple « Marché Dantokpa ⇄ Carrefour Godomey ».
  final String nom;

  /// Couleur de la ligne sur la carte.
  final Color couleur;

  /// Identifiants des arrêts, dans l'ordre de l'aller.
  final List<String> arretIds;

  /// Prix d'un trajet sur cette ligne, en FCFA.
  final int tarif;

  const Ligne({
    required this.id,
    required this.numero,
    required this.nom,
    required this.couleur,
    required this.arretIds,
    required this.tarif,
  });

  factory Ligne.fromJson(Map<String, dynamic> json) => Ligne(
    id: json['id'] as String,
    numero: json['numero'] as String,
    nom: json['nom'] as String,
    couleur: couleurDepuisHex(json['couleur'] as String),
    arretIds: List<String>.from(json['arret_ids'] as List),
    tarif: json['tarif'] as int,
  );

  String get premierArretId => arretIds.first;
  String get dernierArretId => arretIds.last;
}

/// Sens de circulation d'un bus sur sa ligne.
enum Sens {
  /// Du premier arrêt vers le dernier.
  aller,

  /// Du dernier arrêt vers le premier.
  retour;

  static Sens fromJson(String valeur) => Sens.values.byName(valeur);
}

/// Convertit « #1E88E5 » en couleur (gris si le format est invalide).
Color couleurDepuisHex(String hex) {
  final valeur = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return valeur == null ? Colors.grey : Color(0xFF000000 | valeur);
}
