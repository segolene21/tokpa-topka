import 'package:material_ui/material_ui.dart';

import '../data/transport_repository.dart';
import '../models/arret.dart';
import '../models/passage.dart';
import '../services/favoris_service.dart';
import '../services/localisation_service.dart';
import '../utils/format.dart';
import '../widgets/badge_ligne.dart';

/// Écran 4 : le client indique où il est et où il va ; l'application lui
/// indique l'arrêt où monter, la ligne à prendre, le prix et le temps d'attente.
///
/// S'il partage sa position, le départ vaut « Ma position ». Sinon, il choisit
/// simplement l'arrêt où il se trouve (raccourcis : favoris et derniers arrêts).
class OuAllerScreen extends StatefulWidget {
  const OuAllerScreen({super.key});

  @override
  State<OuAllerScreen> createState() => _OuAllerScreenState();
}

/// Les deux champs du formulaire de trajet.
enum _Champ { depart, destination }

class _OuAllerScreenState extends State<OuAllerScreen> {
  final _repo = TransportRepository.instance;
  final _localisation = LocalisationService.instance;
  final _recherche = TextEditingController();
  Arret? _destination;

  /// Arrêt de départ choisi à la main. S'il est vide, on part de la position.
  Arret? _depart;

  /// Champ que le voyageur a touché pour le modifier.
  _Champ? _champTouche;

  /// Derniers arrêts choisis, proposés en raccourci (le plus récent d'abord).
  /// Gardés le temps que l'appli est ouverte, sur le téléphone seulement.
  static final List<String> _recents = [];

  bool get _positionConnue => _localisation.position.value != null;
  bool get _departConnu => _depart != null || _positionConnue;

  /// Champ dont on affiche le choix d'arrêt : celui que le voyageur a touché,
  /// sinon le premier qui manque (d'abord « Où êtes-vous ? », puis « Où allez-vous ? »).
  _Champ? get _champActif {
    if (_champTouche != null) return _champTouche;
    if (!_departConnu) return _Champ.depart;
    if (_destination == null) return _Champ.destination;
    return null;
  }

  @override
  void initState() {
    super.initState();
    // Si la position arrive après coup, le départ devient « Ma position ».
    _localisation.position.addListener(_positionChangee);
  }

  void _positionChangee() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _localisation.position.removeListener(_positionChangee);
    _recherche.dispose();
    super.dispose();
  }

  void _choisirArret(_Champ champ, Arret arret) {
    _recents
      ..remove(arret.id)
      ..insert(0, arret.id);
    if (_recents.length > 4) _recents.removeLast();
    _fermerChoix(() {
      if (champ == _Champ.depart) {
        _depart = arret;
      } else {
        _destination = arret;
      }
    });
  }

  void _fermerChoix(void Function() choix) {
    FocusScope.of(context).unfocus();
    _recherche.clear();
    setState(() {
      choix();
      _champTouche = null;
    });
  }

  void _toucher(_Champ champ) {
    _recherche.clear();
    setState(() => _champTouche = _champActif == champ ? null : champ);
  }

  /// Échange le départ et la destination, pour le trajet retour.
  void _inverser() {
    setState(() {
      final ancienDepart = _depart;
      _depart = _destination;
      _destination = ancienDepart;
    });
  }

  Future<void> _utiliserMaPosition() async {
    await _localisation.actualiser();
    if (!mounted) return;
    if (_positionConnue) {
      _fermerChoix(() => _depart = null);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Position non partagée : choisissez votre arrêt.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final champ = _champActif;
    final Widget bas;
    if (champ != null) {
      bas = _choixArret(champ);
    } else {
      bas = _Resultat(
        // Nouvelle clé si le départ ou la destination change : la recherche repart de zéro.
        key: ValueKey('${_depart?.id}-${_destination!.id}'),
        destination: _destination!,
        depart: _depart,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Mon trajet')),
      body: Column(
        children: [
          _formulaire(champ),
          Expanded(child: bas),
        ],
      ),
    );
  }

  /// « Où êtes-vous ? » et « Où allez-vous ? », toujours visibles en haut.
  Widget _formulaire(_Champ? champ) {
    final parPosition = _depart == null && _positionConnue;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      clipBehavior: Clip.antiAlias,
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                _ChampTrajet(
                  icone: parPosition ? Icons.my_location : Icons.trip_origin,
                  valeur: _depart?.nom ?? (parPosition ? 'Ma position' : null),
                  indice: 'Où êtes-vous ?',
                  actif: champ == _Champ.depart,
                  onTap: () => _toucher(_Champ.depart),
                ),
                const Divider(height: 1, indent: 52),
                _ChampTrajet(
                  icone: Icons.place,
                  valeur: _destination?.nom,
                  indice: 'Où allez-vous ?',
                  actif: champ == _Champ.destination,
                  onTap: () => _toucher(_Champ.destination),
                ),
              ],
            ),
          ),
          if (_depart != null && _destination != null)
            IconButton(
              tooltip: 'Inverser',
              icon: const Icon(Icons.swap_vert),
              onPressed: _inverser,
            ),
        ],
      ),
    );
  }

  /// Recherche, raccourcis (ma position, favoris, récents) et liste des arrêts.
  Widget _choixArret(_Champ champ) {
    final filtre = _recherche.text.trim().toLowerCase();
    final arrets =
        _repo.arrets.where((a) => a.nom.toLowerCase().contains(filtre)).toList()
          ..sort((a, b) => a.nom.compareTo(b.nom));
    final proposerPosition =
        champ == _Champ.depart && !(_depart == null && _positionConnue);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: TextField(
            controller: _recherche,
            style: const TextStyle(fontSize: 17),
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: 'Tapez le nom d\'un arrêt',
              border: const OutlineInputBorder(),
              suffixIcon: _recherche.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer',
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(_recherche.clear),
                    ),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (filtre.isEmpty)
          ValueListenableBuilder<Set<String>>(
            valueListenable: FavorisService.instance.favoris,
            builder: (context, favoris, _) {
              final connus = {for (final a in _repo.arrets) a.id};
              final raccourcis = [
                ...favoris.where(connus.contains),
                ..._recents.where((id) => !favoris.contains(id)),
              ];
              if (!proposerPosition && raccourcis.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      if (proposerPosition)
                        ActionChip(
                          avatar: const Icon(Icons.my_location, size: 18),
                          label: const Text('Ma position'),
                          onPressed: _utiliserMaPosition,
                        ),
                      for (final id in raccourcis)
                        ActionChip(
                          avatar: Icon(
                            favoris.contains(id) ? Icons.star : Icons.history,
                            size: 18,
                            color: favoris.contains(id) ? Colors.amber : null,
                          ),
                          label: Text(_repo.arret(id).nom),
                          onPressed: () => _choisirArret(champ, _repo.arret(id)),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        Expanded(
          child: arrets.isEmpty
              ? const Center(child: Text('Aucun arrêt ne correspond.'))
              : ListView(
                  children: [
                    for (final arret in arrets)
                      ListTile(
                        leading: const Icon(Icons.place_outlined),
                        title: Text(arret.nom),
                        onTap: () => _choisirArret(champ, arret),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// Un champ du formulaire, présenté comme une case à remplir.
class _ChampTrajet extends StatelessWidget {
  const _ChampTrajet({
    required this.icone,
    required this.valeur,
    required this.indice,
    required this.actif,
    required this.onTap,
  });

  final IconData icone;
  final String? valeur;
  final String indice;
  final bool actif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: actif ? theme.colorScheme.primaryContainer.withValues(alpha: 0.5) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Icon(icone, color: theme.colorScheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  valeur ?? indice,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: valeur == null ? FontWeight.normal : FontWeight.w600,
                    color: valeur == null ? theme.colorScheme.onSurfaceVariant : null,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Résultat de la recherche : trajets proposés par l'API, actualisés en continu.
class _Resultat extends StatefulWidget {
  const _Resultat({super.key, required this.destination, required this.depart});

  final Arret destination;

  /// Arrêt de départ choisi à la main, ou `null` si on utilise la position.
  final Arret? depart;

  @override
  State<_Resultat> createState() => _ResultatState();
}

class _ResultatState extends State<_Resultat> {
  late final Stream<ReponseTrajets> _trajets = TransportRepository.instance.trajetsVers(
    widget.destination.id,
    widget.depart?.position ?? LocalisationService.instance.positionOuDefaut,
  );

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Lignes à prendre', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        StreamBuilder<ReponseTrajets>(
          stream: _trajets,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Pas de connexion : réessayez dans un instant.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final reponse = snapshot.data!;
            if (reponse.aPied) {
              final distance = reponse.distanceDestination.toDouble();
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.directions_walk),
                  title: const Text('Vous êtes tout près !'),
                  subtitle: Text(
                    '${formatDistance(distance)} à pied, '
                    'environ ${formatDuree(dureeTrajet(distance, vitesseMarche))}.',
                  ),
                ),
              );
            }
            if (reponse.trajets.isEmpty) {
              return const Text('Aucune ligne directe ne dessert cet arrêt.');
            }
            return Column(
              children: [
                for (final trajet in reponse.trajets)
                  _CarteTrajet(trajet: trajet),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CarteTrajet extends StatelessWidget {
  const _CarteTrajet({required this.trajet});

  final Trajet trajet;

  @override
  Widget build(BuildContext context) {
    final ligne = TransportRepository.instance.ligne(trajet.ligneId);
    final styleTitre = Theme.of(context).textTheme.titleMedium;
    final prochain = trajet.prochainBus;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                BadgeLigne(ligne),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('Ligne ${ligne.numero}', style: styleTitre),
                ),
                Text(
                  formatPrix(trajet.tarif),
                  style: styleTitre?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            // Inutile de dire de marcher si on est déjà à l'arrêt.
            if (trajet.marche > 30)
              _Etape(
                icone: Icons.directions_walk,
                texte: 'Marchez jusqu\'à ${trajet.depart.nom}',
                detail:
                    '${formatDistance(trajet.marche.toDouble())} · '
                    '${formatDuree(trajet.tempsMarche)}',
              ),
            _Etape(
              icone: Icons.directions_bus,
              texte:
                  'Prenez la ligne ${ligne.numero} direction ${trajet.direction}',
              detail: null,
            ),
            _Etape(
              icone: Icons.flag,
              texte: 'Descendez à ${trajet.arrivee.nom}',
              detail: null,
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                prochain == null
                    ? 'Aucun bus en service sur cette ligne'
                    : 'Prochain bus à ${trajet.depart.nom} dans ${formatDuree(prochain.attente)}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Etape extends StatelessWidget {
  const _Etape({
    required this.icone,
    required this.texte,
    required this.detail,
  });

  final IconData icone;
  final String texte;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(texte),
                if (detail != null)
                  Text(detail!, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
