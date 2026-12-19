import 'package:material_ui/material_ui.dart';

import '../data/transport_repository.dart';
import '../models/bus.dart';
import '../services/localisation_service.dart';
import '../utils/circuit.dart';
import '../utils/format.dart';
import '../widgets/badge_ligne.dart';
import 'ligne_screen.dart';

/// Écran 2 : détail d'un arrêt, avec les prochains bus et leur temps d'arrivée.
class ArretScreen extends StatelessWidget {
  const ArretScreen({super.key, required this.arretId});

  final String arretId;

  @override
  Widget build(BuildContext context) {
    final repo = TransportRepository.instance;
    final arret = repo.arret(arretId);
    final lignes = repo.lignesDesservant(arretId);
    final maPosition = LocalisationService.instance.position.value;

    return Scaffold(
      appBar: AppBar(title: Text(arret.nom)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (maPosition != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                children: [
                  const Icon(Icons.directions_walk),
                  const SizedBox(width: 8),
                  Text(
                    'À ${formatDistance(distanceEntre(maPosition, arret.position))} de vous',
                  ),
                ],
              ),
            ),
          Text('Lignes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final ligne in lignes)
            Card(
              child: ListTile(
                leading: BadgeLigne(ligne),
                title: Text(repo.nomLigne(ligne)),
                subtitle: Text(formatPrix(ligne.tarif)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => LigneScreen(ligneId: ligne.id)),
                ),
              ),
            ),
          const SizedBox(height: 24),
          Text('Prochains bus', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          StreamBuilder<List<Bus>>(
            stream: repo.busEnDirect,
            initialData: repo.busActuels,
            builder: (context, snapshot) {
              final prochains = repo.prochainsBus(arretId, snapshot.data ?? const []);
              if (prochains.isEmpty) {
                return const Text('Aucun bus en service sur ces lignes pour le moment.');
              }
              return Column(
                children: [
                  for (final p in prochains)
                    Card(
                      child: ListTile(
                        leading: BadgeLigne(p.ligne),
                        title: Text('Direction ${repo.direction(p.ligne, p.sens)}'),
                        subtitle: Text('${p.bus.immatriculation} · à ${formatDistance(p.distance)}'),
                        trailing: Text(
                          formatDuree(p.attente),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
