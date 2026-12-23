import 'package:material_ui/material_ui.dart';

import 'ecran_ouverture.dart';

/// Un membre de l'équipe et ce qu'il a réalisé.
class Membre {
  final String nom;
  final String role;
  const Membre(this.nom, this.role);
}

/// Équipe du projet.
const List<Membre> equipe = [
  Membre('Ségolène DEGUI', 'Coordination, API et application client'),
  Membre('Hans TALABI', 'API : liste des bus (/flotte) et tests'),
  Membre('Eloïne ADJE', 'Application chauffeur'),
  Membre('Dulcina DAVID', 'Arrêts favoris'),
  Membre('Eriel ATTINKANME', 'Logo et icône de l\'application'),
  Membre('Parmenas ASSOSSOU', 'Données réelles : arrêts, lignes et tarifs'),
];

/// Présentation du projet et de l'équipe.
class AProposScreen extends StatelessWidget {
  const AProposScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('À propos')),
      body: ListView(
        children: [
          Container(
            color: bleuNuit,
            padding: const EdgeInsets.symmetric(vertical: 32),
            child: Column(
              children: [
                Image.asset('assets/bus.png', height: 90),
                const SizedBox(height: 16),
                const Text(
                  'Tokpa-Tokpa',
                  style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text('Vos bus en temps réel', style: TextStyle(color: vertLogo)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Le projet', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                const Text(
                  'À Cotonou, on ne sait jamais quand le prochain bus Tokpa-Tokpa va passer '
                  'ni combien coûte le trajet. Tokpa-Tokpa montre les arrêts autour de vous, '
                  'les bus en temps réel, le temps d\'attente et le prix, et vous indique '
                  'quelle ligne prendre pour aller où vous voulez.',
                ),
                const SizedBox(height: 24),
                Text('Comment ça marche ?', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                const _Point(
                  icone: Icons.phone_android,
                  texte:
                      'Le téléphone du chauffeur envoie la position du bus toutes les '
                      'quelques secondes.',
                ),
                const _Point(
                  icone: Icons.dns_outlined,
                  texte:
                      'Le serveur situe le bus sur sa ligne et calcule le temps qu\'il '
                      'lui faut pour arriver à chaque arrêt.',
                ),
                const _Point(
                  icone: Icons.map_outlined,
                  texte: 'L\'application affiche les bus sur la carte et le temps d\'attente.',
                ),
                const SizedBox(height: 24),
                Text('L\'équipe', style: theme.textTheme.titleMedium),
              ],
            ),
          ),
          for (final membre in equipe)
            ListTile(
              leading: CircleAvatar(
                backgroundColor: bleuNuit,
                foregroundColor: Colors.white,
                child: Text(membre.nom.substring(0, 1)),
              ),
              title: Text(membre.nom),
              subtitle: Text(membre.role),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Cartes : © contributeurs OpenStreetMap.\n'
              'Les arrêts, lignes et tarifs affichés sont des données de démonstration.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icone, required this.texte});

  final IconData icone;
  final String texte;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, size: 22, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(texte)),
        ],
      ),
    );
  }
}
