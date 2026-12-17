import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/transport_repository.dart';
import '../models/bus.dart';
import '../utils/format.dart';
import '../widgets/badge_ligne.dart';
import '../widgets/carte_de_base.dart';
import 'arret_screen.dart';

/// Détail d'une ligne : itinéraire sur la carte, tarif, arrêts et bus en direct.
class LigneScreen extends StatelessWidget {
  const LigneScreen({super.key, required this.ligneId});

  final String ligneId;

  @override
  Widget build(BuildContext context) {
    final repo = TransportRepository.instance;
    final ligne = repo.ligne(ligneId);
    final arrets = [for (final id in ligne.arretIds) repo.arret(id)];
    final points = <LatLng>[for (final a in arrets) a.position];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            BadgeLigne(ligne),
            const SizedBox(width: 12),
            Text('Ligne ${ligne.numero}'),
          ],
        ),
      ),
      body: Column(
        children: [
          SizedBox(
            height: 260,
            child: StreamBuilder<List<Bus>>(
              stream: repo.busEnDirect,
              initialData: repo.busActuels,
              builder: (context, snapshot) {
                final bus = (snapshot.data ?? const <Bus>[]).where((b) => b.ligneId == ligneId);
                return FlutterMap(
                  options: MapOptions(
                    initialCameraFit: CameraFit.bounds(
                      bounds: LatLngBounds.fromPoints(points),
                      padding: const EdgeInsets.all(32),
                    ),
                  ),
                  children: [
                    coucheOpenStreetMap(),
                    PolylineLayer(
                      polylines: [Polyline(points: points, color: ligne.couleur, strokeWidth: 5)],
                    ),
                    MarkerLayer(markers: [for (final a in arrets) marqueurArret(a)]),
                    MarkerLayer(markers: [for (final b in bus) marqueurBus(b, ligne)]),
                    attributionOpenStreetMap(),
                  ],
                );
              },
            ),
          ),
          ListTile(
            title: Text(repo.nomLigne(ligne)),
            subtitle: const Text('Tarif unique pour tout trajet sur la ligne'),
            trailing: Text(
              formatPrix(ligne.tarif),
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView.builder(
              itemCount: arrets.length,
              itemBuilder: (context, index) {
                final arret = arrets[index];
                return ListTile(
                  leading: Icon(
                    index == 0 || index == arrets.length - 1 ? Icons.trip_origin : Icons.circle,
                    color: ligne.couleur,
                    size: index == 0 || index == arrets.length - 1 ? 24 : 14,
                  ),
                  title: Text(arret.nom),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => ArretScreen(arretId: arret.id)),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
