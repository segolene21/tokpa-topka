import 'package:material_ui/material_ui.dart';

import '../data/transport_repository.dart';
import '../models/passage.dart';
import '../services/favoris_service.dart';
import '../services/localisation_service.dart';
import '../utils/format.dart';
import '../utils/geo.dart';
import '../widgets/badge_ligne.dart';
import 'ligne_screen.dart';

/// Écran 2 : détail d'un arrêt, avec les prochains bus et leur temps d'arrivée.
class ArretScreen extends StatefulWidget {
  const ArretScreen({super.key, required this.arretId});

  final String arretId;

  @override
  State<ArretScreen> createState() => _ArretScreenState();
}

class _ArretScreenState extends State<ArretScreen> {
  final _repo = TransportRepository.instance;

  /// Flux créé une seule fois : il interroge l'API tant que l'écran est ouvert.
  late final Stream<List<ProchainBus>> _prochainsBus = _repo.prochainsBus(widget.arretId);

  @override
  Widget build(BuildContext context) {
    final arret = _repo.arret(widget.arretId);
    final lignes = _repo.lignesDesservant(widget.arretId);
    final maPosition = LocalisationService.instance.position.value;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
  title: Text(arret.nom),
  actions: [
    ValueListenableBuilder<Set<String>>(
      valueListenable: FavorisService.instance.favoris,
      builder: (context, favoris, _) => IconButton(
        tooltip: 'Favori',
        icon: Icon(favoris.contains(arret.id) ? Icons.star : Icons.star_border),
        onPressed: () => FavorisService.instance.basculer(arret.id),
      ),
    ),
  ],
),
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
                  Text('À ${formatDistance(distanceEntre(maPosition, arret.position))} de vous'),
                ],
              ),
            ),
          Text('Lignes', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final ligne in lignes)
            Card(
              child: ListTile(
                leading: BadgeLigne(ligne),
                title: Text(ligne.nom),
                subtitle: Text(formatPrix(ligne.tarif)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    Navigator.of(context)
                        .push(MaterialPageRoute(builder: (_) => LigneScreen(ligneId: ligne.id))),
              ),
            ),
          const SizedBox(height: 24),
          Text('Prochains bus', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          StreamBuilder<List<ProchainBus>>(
            stream: _prochainsBus,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Text(
                  'Pas de connexion : l\'heure du bus n\'est pas disponible.',
                  style: TextStyle(color: theme.colorScheme.error),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final prochains = snapshot.data!;
              if (prochains.isEmpty) {
                return const Text('Aucun bus en service sur ces lignes pour le moment.');
              }
              return Column(
                children: [
                  for (final p in prochains)
                    Card(
                      child: ListTile(
                        leading: BadgeLigne(_repo.ligne(p.ligneId)),
                        title: Text('Direction ${p.direction}'),
                        subtitle: Text(
                          '${p.immatriculation} · à ${formatDistance(p.distance.toDouble())}',
                        ),
                        trailing: Text(
                          formatDuree(p.attente),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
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
