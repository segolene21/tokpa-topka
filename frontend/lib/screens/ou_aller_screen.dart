import 'package:material_ui/material_ui.dart';

import '../data/transport_repository.dart';
import '../models/arret.dart';
import '../models/bus.dart';
import '../services/localisation_service.dart';
import '../utils/circuit.dart';
import '../utils/format.dart';
import '../widgets/badge_ligne.dart';

/// En dessous de cette distance, on conseille simplement d'y aller à pied.
const double _distanceAPied = 500;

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
      body: _destination == null ? _choixDestination() : _resultat(_destination!),
    );
  }

  Widget _choixDestination() {
    final filtre = _recherche.text.trim().toLowerCase();
    final arrets = _repo.arrets.where((a) => a.nom.toLowerCase().contains(filtre)).toList()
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
              : ListView.builder(
                  itemCount: arrets.length,
                  itemBuilder: (context, index) {
                    final arret = arrets[index];
                    return ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(arret.nom),
                      onTap: () {
                        FocusScope.of(context).unfocus();
                        setState(() => _destination = arret);
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _resultat(Arret destination) {
    final localisation = LocalisationService.instance;
    final position = localisation.positionOuDefaut;
    final trajets = _repo.trajetsVers(destination.id, position);
    final distanceDestination = distanceEntre(position, destination.position);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            const Icon(Icons.flag),
            const SizedBox(width: 8),
            Expanded(
              child: Text(destination.nom, style: Theme.of(context).textTheme.titleLarge),
            ),
            TextButton(
              onPressed: () => setState(() => _destination = null),
              child: const Text('Changer'),
            ),
          ],
        ),
        if (localisation.position.value == null)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Votre position est inconnue : le calcul part du centre de Cotonou.',
              style: TextStyle(color: Colors.orange),
            ),
          ),
        const SizedBox(height: 8),
        if (distanceDestination < _distanceAPied)
          Card(
            child: ListTile(
              leading: const Icon(Icons.directions_walk),
              title: const Text('Vous êtes tout près !'),
              subtitle: Text(
                '${formatDistance(distanceDestination)} à pied, '
                'environ ${formatDuree(dureeTrajet(distanceDestination, vitesseMarche))}.',
              ),
            ),
          )
        else if (trajets.isEmpty)
          const Text('Aucune ligne directe ne dessert cet arrêt.')
        else
          for (final trajet in trajets) _CarteTrajet(trajet: trajet),
      ],
    );
  }
}

class _CarteTrajet extends StatelessWidget {
  const _CarteTrajet({required this.trajet});

  final Trajet trajet;

  @override
  Widget build(BuildContext context) {
    final repo = TransportRepository.instance;
    final ligne = trajet.ligne;
    final styleTitre = Theme.of(context).textTheme.titleMedium;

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
                Expanded(child: Text('Ligne ${ligne.numero}', style: styleTitre)),
                Text(
                  formatPrix(ligne.tarif),
                  style: styleTitre?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const Divider(height: 24),
            _Etape(
              icone: Icons.directions_walk,
              texte: 'Marchez jusqu\'à ${trajet.depart.nom}',
              detail: '${formatDistance(trajet.marche)} · '
                  '${formatDuree(dureeTrajet(trajet.marche, vitesseMarche))}',
            ),
            _Etape(
              icone: Icons.directions_bus,
              texte: 'Prenez la ligne ${ligne.numero} '
                  'direction ${repo.direction(ligne, trajet.sens)}',
              detail: null,
            ),
            _Etape(icone: Icons.flag, texte: 'Descendez à ${trajet.arrivee.nom}', detail: null),
            const SizedBox(height: 8),
            StreamBuilder<List<Bus>>(
              stream: repo.busEnDirect,
              initialData: repo.busActuels,
              builder: (context, snapshot) {
                final prochains = repo.prochainsBus(
                  trajet.depart.id,
                  snapshot.data ?? const [],
                  ligneId: ligne.id,
                  sens: trajet.sens,
                );
                final texte = prochains.isEmpty
                    ? 'Aucun bus en service sur cette ligne'
                    : 'Prochain bus à ${trajet.depart.nom} dans ${formatDuree(prochains.first.attente)}';
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(texte, style: const TextStyle(fontWeight: FontWeight.bold)),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Etape extends StatelessWidget {
  const _Etape({required this.icone, required this.texte, required this.detail});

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
