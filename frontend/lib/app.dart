import 'package:material_ui/material_ui.dart';

import 'data/transport_repository.dart';
import 'screens/carte_screen.dart';
import 'screens/ecran_ouverture.dart';
import 'screens/lignes_screen.dart';
import 'screens/ou_aller_screen.dart';

class TokpaTokpaApp extends StatelessWidget {
  const TokpaTokpaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tokpa-Tokpa',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF00843D)),
      home: const Chargement(),
    );
  }
}

/// Charge les arrêts et les lignes depuis l'API pendant l'animation
/// d'ouverture, puis affiche l'accueil.
class Chargement extends StatefulWidget {
  const Chargement({super.key});

  @override
  State<Chargement> createState() => _ChargementState();
}

class _ChargementState extends State<Chargement> {
  final _repo = TransportRepository.instance;
  late Future<void> _chargement = _repo.charger();

  /// Devient vrai quand le bus de l'écran d'ouverture a quitté l'écran.
  bool _ouvertureTerminee = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: FutureBuilder<void>(
        key: ValueKey(_ouvertureTerminee),
        future: _chargement,
        builder: _construire,
      ),
    );
  }

  Widget _construire(BuildContext context, AsyncSnapshot<void> snapshot) {
    final charge = snapshot.connectionState == ConnectionState.done;
    if (charge && snapshot.hasError) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off, size: 64),
                const SizedBox(height: 16),
                Text(
                  'Pas de connexion',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Vérifiez votre connexion internet, puis réessayez.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => setState(() => _chargement = _repo.charger()),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Réessayer'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (!_ouvertureTerminee) {
      return EcranOuverture(
        pret: charge,
        onTermine: () => setState(() => _ouvertureTerminee = true),
      );
    }
    return const Accueil();
  }
}

/// Écran principal avec la barre de navigation du bas.
class Accueil extends StatefulWidget {
  const Accueil({super.key});

  @override
  State<Accueil> createState() => _AccueilState();
}

class _AccueilState extends State<Accueil> {
  int _onglet = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _onglet,
        children: [
          CarteScreen(onChoisirTrajet: () => setState(() => _onglet = 2)),
          const LignesScreen(),
          const OuAllerScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _onglet,
        onDestinationSelected: (i) => setState(() => _onglet = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: 'Carte',
          ),
          NavigationDestination(
            icon: Icon(Icons.route_outlined),
            selectedIcon: Icon(Icons.route),
            label: 'Lignes',
          ),
          NavigationDestination(icon: Icon(Icons.search), label: 'Où aller ?'),
        ],
      ),
    );
  }
}
