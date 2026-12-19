import 'package:material_ui/material_ui.dart';

import '../data/transport_repository.dart';
import '../utils/format.dart';
import '../widgets/badge_ligne.dart';
import 'ligne_screen.dart';

/// Écran 3 : liste des lignes et de leurs tarifs.
class LignesScreen extends StatelessWidget {
  const LignesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = TransportRepository.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Lignes et tarifs')),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: repo.lignes.length,
        itemBuilder: (context, index) {
          final ligne = repo.lignes[index];
          return Card(
            child: ListTile(
              leading: BadgeLigne(ligne, taille: 40),
              title: Text(repo.nomLigne(ligne)),
              subtitle: Text('${ligne.arretIds.length} arrêts'),
              trailing: Text(
                formatPrix(ligne.tarif),
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              onTap: () =>
                  Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => LigneScreen(ligneId: ligne.id))),
            ),
          );
        },
      ),
    );
  }
}
