import 'package:material_ui/material_ui.dart';

import '../data/transport_repository.dart';
import '../models/arret.dart';
import '../models/passage.dart';
import '../services/favoris_service.dart';
import '../services/localisation_service.dart';
import '../utils/format.dart';
import '../widgets/badge_ligne.dart';

/// Écran 4 : le client choisit une destination et l'application lui indique
/// l'arrêt où monter, la ligne à prendre, le prix et le temps d'attente.
class OuAllerScreen extends StatefulWidget {
  const OuAllerScreen({super.key});

  @override
  State<OuAllerScreen> createState() => _OuAllerScreenState();
}

class _OuAllerScreenState extends State<OuAllerScreen> {
  final _repo = TransportRepository.instance;
  final _localisation = LocalisationService.instance;
  final _recherche = TextEditingController();
  Arret? _destination;

  /// Arrêt de départ choisi par le voyageur quand il ne partage pas sa position.
  Arret? _depart;

  bool get _positionConnue => _localisation.position.value != null;

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  void _choisir(void Function() choix) {
    FocusScope.of(context).unfocus();
    _recherche.clear();
    setState(choix);
  }

  Future<void> _utiliserMaPosition() async {
    await _localisation.actualiser();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final Widget corps;
    if (_destination == null) {
      corps = _listeArrets(
        indice: 'Rechercher un arrêt (ex. : Dantokpa)',
        onChoix: (arret) => _choisir(() => _destination = arret),
      );
    } else if (!_positionConnue && _depart == null) {
      // Sans position, le voyageur indique simplement d'où il part.
      corps = _listeArrets(
        indice: 'Rechercher mon arrêt de départ',
        entete: _EnteteDepart(onUtiliserPosition: _utiliserMaPosition),
        onChoix: (arret) => _choisir(() => _depart = arret),
      );
    } else {
      corps = _Resultat(
        // Nouvelle clé si la destination ou le départ change : la recherche repart de zéro.
        key: ValueKey('${_destination!.id}-${_depart?.id}'),
        destination: _destination!,
        depart: _positionConnue ? null : _depart,
        onChanger: () => setState(() => _destination = null),
        onChangerDepart: () => setState(() => _depart = null),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Où allez-vous ?')),
      body: corps,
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

/// Affiché quand le voyageur ne partage pas sa position.
class _EnteteDepart extends StatelessWidget {
  const _EnteteDepart({required this.onUtiliserPosition});

  final VoidCallback onUtiliserPosition;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('De quel arrêt partez-vous ?', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Votre position n\'est pas partagée : choisissez l\'arrêt où vous attendez le bus.',
          ),
          TextButton.icon(
            onPressed: onUtiliserPosition,
            icon: const Icon(Icons.my_location),
            label: const Text('Utiliser plutôt ma position'),
          ),
        ],
      ),
    );
  }
}

/// Résultat de la recherche : trajets proposés par l'API, actualisés en continu.
class _Resultat extends StatefulWidget {
  const _Resultat({
    super.key,
    required this.destination,
    required this.depart,
    required this.onChanger,
    required this.onChangerDepart,
  });

  final Arret destination;

  /// Arrêt de départ choisi à la main, ou `null` si on utilise la position.
  final Arret? depart;
  final VoidCallback onChanger;
  final VoidCallback onChangerDepart;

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
        Row(
          children: [
            const Icon(Icons.flag),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                widget.destination.nom,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(
              onPressed: widget.onChanger,
              child: const Text('Changer'),
            ),
          ],
        ),
        if (widget.depart != null)
          Row(
            children: [
              const Icon(Icons.trip_origin),
              const SizedBox(width: 8),
              Expanded(child: Text('Départ : ${widget.depart!.nom}')),
              TextButton(onPressed: widget.onChangerDepart, child: const Text('Changer')),
            ],
          ),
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
