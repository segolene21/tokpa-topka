import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/transport_repository.dart';
import '../models/arret.dart';
import '../models/bus.dart';
import '../services/localisation_service.dart';
import '../utils/geo.dart';
import '../utils/format.dart';
import '../widgets/carte_de_base.dart';
import 'arret_screen.dart';

/// Écran 1 : carte avec ma position, les arrêts et les bus en direct.
class CarteScreen extends StatefulWidget {
  const CarteScreen({super.key});

  @override
  State<CarteScreen> createState() => _CarteScreenState();
}

class _CarteScreenState extends State<CarteScreen> {
  final _repo = TransportRepository.instance;
  final _localisation = LocalisationService.instance;
  final _mapController = MapController();

  @override
  void initState() {
    super.initState();
    // Une fois la carte affichée, on demande la position du client.
    WidgetsBinding.instance.addPostFrameCallback((_) => _centrerSurMoi());
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _ouvrirArret(Arret arret) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ArretScreen(arretId: arret.id)));
  }

  Future<void> _centrerSurMoi() async {
    await _localisation.actualiser();
    if (!mounted) return;
    _mapController.move(_localisation.positionOuDefaut, 15);
  }

  Arret _arretLePlusProche(LatLng position) {
    return _repo.arrets.reduce(
      (a, b) => distanceEntre(position, a.position) <= distanceEntre(position, b.position) ? a : b,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset('assets/bus.png', height: 26),
            const SizedBox(width: 10),
            const Text('Tokpa-Tokpa'),
          ],
        ),
      ),
      body: ValueListenableBuilder<LatLng?>(
        valueListenable: _localisation.position,
        builder: (context, maPosition, _) {
          return Stack(
            children: [
              StreamBuilder<List<Bus>>(
                stream: _repo.busEnDirect,
                initialData: _repo.busActuels,
                builder: (context, snapshot) {
                  // En cas d'erreur, on garde les dernières positions connues.
                  final bus = snapshot.hasError ? _repo.busActuels : snapshot.data ?? const <Bus>[];
                  return Stack(
                    children: [
                      FlutterMap(
                        mapController: _mapController,
                        options: MapOptions(
                          initialCenter: maPosition ?? LocalisationService.positionParDefaut,
                          initialZoom: 13.5,
                        ),
                        children: [
                          coucheOpenStreetMap(),
                          PolylineLayer(
                            polylines: [
                              for (final ligne in _repo.lignes)
                                Polyline(
                                  points: [
                                    for (final id in ligne.arretIds) _repo.arret(id).position,
                                  ],
                                  color: ligne.couleur.withValues(alpha: 0.6),
                                  strokeWidth: 4,
                                ),
                            ],
                          ),
                          MarkerLayer(
                            markers: [
                              for (final arret in _repo.arrets)
                                marqueurArret(arret, onTap: () => _ouvrirArret(arret)),
                            ],
                          ),
                          MarkerLayer(
                            markers: [
                              for (final b in bus) marqueurBus(b, _repo.ligne(b.ligneId)),
                              if (maPosition != null) marqueurClient(maPosition),
                            ],
                          ),
                          attributionOpenStreetMap(),
                        ],
                      ),
                      if (snapshot.hasError)
                        Positioned(
                          left: 12,
                          right: 12,
                          bottom: 100,
                          child: Card(
                            color: Colors.red.shade50,
                            child: ListTile(
                              leading: const Icon(Icons.cloud_off),
                              title: const Text('Position des bus indisponible'),
                              subtitle: Text(snapshot.error.toString()),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              Positioned(
                left: 12,
                right: 12,
                top: 12,
                child: ValueListenableBuilder<String?>(
                  valueListenable: _localisation.erreur,
                  builder: (context, erreur, _) => erreur == null
                      ? const SizedBox.shrink()
                      : Card(
                          color: Colors.orange.shade50,
                          child: ListTile(
                            leading: const Icon(Icons.location_off),
                            title: Text(erreur),
                            trailing: TextButton(
                              onPressed: _centrerSurMoi,
                              child: const Text('Réessayer'),
                            ),
                          ),
                        ),
                ),
              ),
              if (maPosition != null)
                Positioned(
                  left: 12,
                  right: 80,
                  bottom: 24,
                  child: Builder(
                    builder: (context) {
                      final arret = _arretLePlusProche(maPosition);
                      return _CarteArretProche(
                        arret: arret,
                        distance: distanceEntre(maPosition, arret.position),
                        onTap: () => _ouvrirArret(arret),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _centrerSurMoi,
        tooltip: 'Ma position',
        child: const Icon(Icons.my_location),
      ),
    );
  }
}

class _CarteArretProche extends StatelessWidget {
  const _CarteArretProche({required this.arret, required this.distance, required this.onTap});

  final Arret arret;
  final double distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.directions_walk),
        title: Text(arret.nom),
        subtitle: Text('Arrêt le plus proche · ${formatDistance(distance)}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
