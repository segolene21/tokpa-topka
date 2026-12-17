import 'package:material_ui/material_ui.dart';

import '../models/ligne.dart';

/// Pastille colorée avec le numéro de la ligne.
class BadgeLigne extends StatelessWidget {
  const BadgeLigne(this.ligne, {super.key, this.taille = 32});

  final Ligne ligne;
  final double taille;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: taille,
      height: taille,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: ligne.couleur, borderRadius: BorderRadius.circular(8)),
      child: Text(
        ligne.numero,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: taille * 0.5,
        ),
      ),
    );
  }
}
