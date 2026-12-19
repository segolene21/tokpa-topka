import 'package:material_ui/material_ui.dart';

import 'screens/carte_screen.dart';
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
      home: const Accueil(),
    );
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
        children: const [CarteScreen(), LignesScreen(), OuAllerScreen()],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _onglet,
        onDestinationSelected: (i) => setState(() => _onglet = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: 'Carte'),
          NavigationDestination(icon: Icon(Icons.route_outlined), selectedIcon: Icon(Icons.route), label: 'Lignes'),
          NavigationDestination(icon: Icon(Icons.search), label: 'Où aller ?'),
        ],
      ),
    );
  }
}
