import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../data/transport_repository.dart';
import '../models/arret.dart';
import '../models/bus.dart';
import '../models/ligne.dart';
import '../models/passage.dart';
import '../services/localisation_service.dart';
import '../utils/geo.dart';
import '../utils/format.dart';
import '../widgets/carte_de_base.dart';
import 'a_propos_screen.dart';
import 'arret_screen.dart';

/// Écran 1 : carte avec ma position, les arrêts et les bus en direct.
class CarteScreen extends StatefulWidget {
  const CarteScreen({super.key, this.onChoisirTrajet});

  /// Ouvre l'onglet « Où aller ? », où le voyageur indique où il est et où il va.
  final VoidCallback? onChoisirTrajet;

  @override
  State<CarteScreen> createState() => _CarteScreenState();
}

class _CarteScreenState extends State<CarteScreen> {
  final _repo = TransportRepository.instance;
  final _localisation = LocalisationService.instance;
  final _mapController = MapController();

  /// Vrai quand le voyageur a fermé le message sur sa position.
  bool _messagePositionFerme = false;

  /// Ligne choisie dans le filtre, ou null pour afficher toutes les lignes.
  String? _ligneFiltre;

  List<Ligne> get _lignesAffichees =>
      _ligneFiltre == null ? _repo.lignes : [_repo.ligne(_ligneFiltre!)];

  List<Arret> get _arretsAffiches => _ligneFiltre == null
      ? _repo.arrets
      : [for (final id in _repo.ligne(_ligneFiltre!).arretIds) _repo.arret(id)];

  void _filtrer(String? ligneId) {
    setState(() => _ligneFiltre = ligneId);
    if (ligneId == null) return;
    // On cadre la carte sur la ligne choisie.
    _mapController.fitCamera(
      CameraFit.bounds(
        bounds: LatLngBounds.fromPoints([for (final a in _arretsAffiches) a.position]),
        padding: const EdgeInsets.fromLTRB(40, 90, 40, 130),
      ),
    );
  }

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
    setState(() => _messagePositionFerme = false);
    await _localisation.actualiser();
    if (!mounted) return;
    _mapController.move(_localisation.positionOuDefaut, 15);
  }

  Arret _arretLePlusProche(LatLng position) {
    return _arretsAffiches.reduce(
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
        actions: [
          IconButton(
            tooltip: 'À propos',
            icon: const Icon(Icons.info_outline),
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const AProposScreen())),
          ),
        ],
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
                  final tousLesBus = snapshot.hasError
                      ? _repo.busActuels
                      : snapshot.data ?? const <Bus>[];
                  final bus = [
                    for (final b in tousLesBus)
                      if (_ligneFiltre == null || b.ligneId == _ligneFiltre) b,
                  ];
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
                              for (final ligne in _lignesAffichees)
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
                              for (final arret in _arretsAffiches)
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
                              title: const Text('Pas de connexion'),
                              subtitle: const Text('Les bus ne sont pas visibles pour le moment.'),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 8,
                child: _FiltreLignes(
                  lignes: _repo.lignes,
                  selection: _ligneFiltre,
                  onChoix: _filtrer,
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                top: 60,
                child: ValueListenableBuilder<String?>(
                  valueListenable: _localisation.erreur,
                  // Sans position, l'appli marche quand même : on le dit simplement,
                  // et le voyageur peut fermer le message.
                  builder: (context, erreur, _) => erreur == null || _messagePositionFerme
                      ? const SizedBox.shrink()
                      : Card(
                          color: Colors.orange.shade50,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              ListTile(
                                leading: const Icon(Icons.location_off),
                                title: Text(erreur),
                                subtitle: const Text(
                                  'Touchez un arrêt sur la carte, ou dites où vous êtes '
                                  'et où vous allez.',
                                ),
                                trailing: IconButton(
                                  tooltip: 'Fermer',
                                  icon: const Icon(Icons.close),
                                  onPressed: () => setState(() => _messagePositionFerme = true),
                                ),
                              ),
                              if (widget.onChoisirTrajet != null)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(0, 0, 8, 8),
                                  child: FilledButton.icon(
                                    onPressed: widget.onChoisirTrajet,
                                    icon: const Icon(Icons.directions_bus),
                                    label: const Text('Choisir mon trajet'),
                                  ),
                                ),
                            ],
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
                        // Nouvelle clé quand l'arrêt ou le filtre change :
                        // le prochain bus est redemandé à l'API.
                        key: ValueKey('${arret.id}-$_ligneFiltre'),
                        arret: arret,
                        ligneId: _ligneFiltre,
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

/// Pastilles en haut de la carte pour n'afficher qu'une ligne.
class _FiltreLignes extends StatelessWidget {
  const _FiltreLignes({required this.lignes, required this.selection, required this.onChoix});

  final List<Ligne> lignes;
  final String? selection;
  final ValueChanged<String?> onChoix;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Toutes les lignes'),
            selected: selection == null,
            onSelected: (_) => onChoix(null),
          ),
          for (final ligne in lignes) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              avatar: CircleAvatar(backgroundColor: ligne.couleur, radius: 8),
              label: Text('Ligne ${ligne.numero}'),
              selected: selection == ligne.id,
              onSelected: (choisie) => onChoix(choisie ? ligne.id : null),
            ),
          ],
        ],
      ),
    );
  }
}

/// Carte en bas de l'écran : arrêt le plus proche et son prochain bus.
class _CarteArretProche extends StatefulWidget {
  const _CarteArretProche({
    super.key,
    required this.arret,
    required this.ligneId,
    required this.distance,
    required this.onTap,
  });

  final Arret arret;

  /// Si une ligne est choisie dans le filtre, seuls ses bus comptent.
  final String? ligneId;
  final double distance;
  final VoidCallback onTap;

  @override
  State<_CarteArretProche> createState() => _CarteArretProcheState();
}

class _CarteArretProcheState extends State<_CarteArretProche> {
  late final Stream<List<ProchainBus>> _prochains = TransportRepository.instance.prochainsBus(
    widget.arret.id,
    ligneId: widget.ligneId,
  );

  @override
  Widget build(BuildContext context) {
    final distance = formatDistance(widget.distance);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.directions_walk),
        title: Text('${widget.arret.nom} · $distance'),
        subtitle: StreamBuilder<List<ProchainBus>>(
          stream: _prochains,
          builder: (context, snapshot) {
            if (snapshot.hasError) return const Text('Arrêt le plus proche');
            if (!snapshot.hasData) return const Text('Recherche du prochain bus…');
            final prochains = snapshot.data!;
            if (prochains.isEmpty) return const Text('Aucun bus en service pour le moment');
            final p = prochains.first;
            final ligne = TransportRepository.instance.ligne(p.ligneId);
            return Text(
              'Ligne ${ligne.numero} vers ${p.direction} : ${formatDuree(p.attente)}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.bold,
              ),
            );
          },
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: widget.onTap,
      ),
    );
  }
}
