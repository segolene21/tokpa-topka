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
  final _recherche = TextEditingController();
  Arret? _destination;

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Où allez-vous ?')),
      body: _destination == null
          ? _choixDestination()
          : _Resultat(
              // Une nouvelle clé par destination : la recherche repart de zéro.
              key: ValueKey(_destination!.id),
              destination: _destination!,
              onChanger: () => setState(() => _destination = null),
            ),
    );
  }

  Widget _choixDestination() {
    final filtre = _recherche.text.trim().toLowerCase();
    final arrets =
        _repo.arrets.where((a) => a.nom.toLowerCase().contains(filtre)).toList()
          ..sort((a, b) => a.nom.compareTo(b.nom));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _recherche,
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Rechercher un arrêt (ex. : Dantokpa)',
              border: OutlineInputBorder(),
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
                            _tuileArret(arret, favori: true),
                          _titreSection('Tous les arrêts'),
                        ],
                        for (final arret in autres)
                          _tuileArret(arret, favori: false),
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

  Widget _tuileArret(Arret arret, {required bool favori}) {
    return ListTile(
      leading: Icon(
        favori ? Icons.star : Icons.place_outlined,
        color: favori ? Colors.amber : null,
      ),
      title: Text(arret.nom),
      onTap: () {
        FocusScope.of(context).unfocus();
        setState(() => _destination = arret);
      },
    );
  }
}

/// Résultat de la recherche : trajets proposés par l'API, actualisés en continu.
class _Resultat extends StatefulWidget {
  const _Resultat({
    super.key,
    required this.destination,
    required this.onChanger,
  });

  final Arret destination;
  final VoidCallback onChanger;

  @override
  State<_Resultat> createState() => _ResultatState();
}

class _ResultatState extends State<_Resultat> {
  final _localisation = LocalisationService.instance;
  late final bool _positionConnue = _localisation.position.value != null;
  late final Stream<ReponseTrajets> _trajets = TransportRepository.instance
      .trajetsVers(widget.destination.id, _localisation.positionOuDefaut);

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
        if (!_positionConnue)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Votre position est inconnue : le calcul part du centre de Cotonou.',
              style: TextStyle(color: Colors.orange),
            ),
          ),
        const SizedBox(height: 8),
        StreamBuilder<ReponseTrajets>(
          stream: _trajets,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Text(
                'Recherche impossible : ${snapshot.error}',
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
