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
/// S'il partage sa position, « Je suis à » vaut « Ma position ». Sinon, il
/// choisit simplement l'arrêt où il se trouve.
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

  bool get _positionConnue => _localisation.position.value != null;
  bool get _departConnu => _depart != null || _positionConnue;

  /// Champ dont on affiche la liste d'arrêts : celui que le voyageur a touché,
  /// sinon le premier qui manque (d'abord « Je suis à », puis « Je vais à »).
  _Champ? get _champActif {
    if (_champTouche != null) return _champTouche;
    if (!_departConnu) return _Champ.depart;
    if (_destination == null) return _Champ.destination;
    return null;
  }

  @override
  void initState() {
    super.initState();
    // Si la position arrive après coup, « Je suis à » passe à « Ma position ».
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

  void _choisir(void Function() choix) {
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

  Future<void> _utiliserMaPosition() async {
    await _localisation.actualiser();
    if (!mounted) return;
    if (_positionConnue) {
      _choisir(() => _depart = null);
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
    if (champ == _Champ.depart) {
      bas = _listeArrets(
        indice: 'Rechercher l\'arrêt où je suis',
        entete: _EnteteDepart(
          positionConnue: _positionConnue,
          utiliseDejaPosition: _depart == null && _positionConnue,
          onUtiliserPosition: _utiliserMaPosition,
        ),
        onChoix: (arret) => _choisir(() => _depart = arret),
      );
    } else if (champ == _Champ.destination) {
      bas = _listeArrets(
        indice: 'Rechercher ma destination (ex. : Zongo)',
        onChoix: (arret) => _choisir(() => _destination = arret),
      );
    } else {
      bas = _Resultat(
        // Nouvelle clé si le départ ou la destination change : la recherche repart de zéro.
        key: ValueKey('${_depart?.id}-${_destination!.id}'),
        destination: _destination!,
        depart: _depart,
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Où allez-vous ?')),
      body: Column(
        children: [
          _formulaire(champ),
          Expanded(child: bas),
        ],
      ),
    );
  }

  /// « Je suis à » et « Je vais à », toujours visibles en haut de l'écran.
  Widget _formulaire(_Champ? champ) {
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Column(
        children: [
          _ChampTrajet(
            icone: Icons.trip_origin,
            libelle: 'Je suis à',
            valeur: _depart?.nom ?? (_positionConnue ? 'Ma position' : null),
            vide: 'Choisir l\'arrêt où je suis',
            actif: champ == _Champ.depart,
            onTap: () => _toucher(_Champ.depart),
          ),
          const Divider(height: 1),
          _ChampTrajet(
            icone: Icons.flag,
            libelle: 'Je vais à',
            valeur: _destination?.nom,
            vide: 'Choisir ma destination',
            actif: champ == _Champ.destination,
            onTap: () => _toucher(_Champ.destination),
          ),
        ],
      ),
    );
  }

  Widget _listeArrets({
    required String indice,
    required ValueChanged<Arret> onChoix,
    Widget? entete,
  }) {
    final filtre = _recherche.text.trim().toLowerCase();
    final arrets =
        _repo.arrets.where((a) => a.nom.toLowerCase().contains(filtre)).toList()
          ..sort((a, b) => a.nom.compareTo(b.nom));

    return Column(
      children: [
        ?entete,
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _recherche,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: indice,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        Expanded(
          child: arrets.isEmpty
              ? const Center(child: Text('Aucun arrêt ne correspond.'))
              : ValueListenableBuilder<Set<String>>(
                  valueListenable: FavorisService.instance.favoris,
                  builder: (context, favoris, _) {
                    final mesFavoris = arrets
                        .where((a) => favoris.contains(a.id))
                        .toList();
                    final autres = arrets
                        .where((a) => !favoris.contains(a.id))
                        .toList();
                    return ListView(
                      children: [
                        if (mesFavoris.isNotEmpty) ...[
                          _titreSection('Mes favoris'),
                          for (final arret in mesFavoris)
                            _tuileArret(arret, favori: true, onChoix: onChoix),
                          _titreSection('Tous les arrêts'),
                        ],
                        for (final arret in autres)
                          _tuileArret(arret, favori: false, onChoix: onChoix),
                      ],
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _titreSection(String titre) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(titre, style: Theme.of(context).textTheme.titleMedium),
    );
  }

  Widget _tuileArret(Arret arret, {required bool favori, required ValueChanged<Arret> onChoix}) {
    return ListTile(
      leading: Icon(
        favori ? Icons.star : Icons.place_outlined,
        color: favori ? Colors.amber : null,
      ),
      title: Text(arret.nom),
      onTap: () => onChoix(arret),
    );
  }
}

/// Un champ du formulaire : « Je suis à … » ou « Je vais à … ».
class _ChampTrajet extends StatelessWidget {
  const _ChampTrajet({
    required this.icone,
    required this.libelle,
    required this.valeur,
    required this.vide,
    required this.actif,
    required this.onTap,
  });

  final IconData icone;
  final String libelle;
  final String? valeur;
  final String vide;
  final bool actif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final couleur = Theme.of(context).colorScheme.primary;
    return ListTile(
      selected: actif,
      leading: Icon(icone),
      title: Text(libelle),
      subtitle: Text(
        valeur ?? vide,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: valeur == null ? couleur : null,
        ),
      ),
      trailing: Icon(actif ? Icons.expand_less : Icons.edit_outlined),
      onTap: onTap,
    );
  }
}

/// En haut de la liste des arrêts de départ.
class _EnteteDepart extends StatelessWidget {
  const _EnteteDepart({
    required this.positionConnue,
    required this.utiliseDejaPosition,
    required this.onUtiliserPosition,
  });

  final bool positionConnue;
  final bool utiliseDejaPosition;
  final VoidCallback onUtiliserPosition;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!positionConnue)
            const Text(
              'Votre position n\'est pas partagée : choisissez l\'arrêt où vous êtes.',
            ),
          if (!utiliseDejaPosition)
            TextButton.icon(
              onPressed: onUtiliserPosition,
              icon: const Icon(Icons.my_location),
              label: const Text('Utiliser ma position'),
            ),
        ],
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
