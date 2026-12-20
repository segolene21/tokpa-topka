import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Couleurs du logo Tokpa-Tokpa.
const Color bleuNuit = Color(0xFF0E2243);
const Color vertLogo = Color(0xFF1FD8A0);
const Color bleuLogo = Color(0xFF1070DE);

/// Écran affiché à l'ouverture de l'appli, pendant le chargement des données.
///
/// Le bus du logo arrive par la gauche, roule sur une route qui défile tant
/// que les données chargent, puis repart vers la droite. [onTermine] est
/// appelé quand il a quitté l'écran : on peut alors afficher l'accueil.
class EcranOuverture extends StatefulWidget {
  const EcranOuverture({super.key, required this.pret, required this.onTermine});

  /// Vrai quand les données sont chargées : le bus peut repartir.
  final bool pret;

  /// Appelé quand le bus a quitté l'écran.
  final VoidCallback onTermine;

  @override
  State<EcranOuverture> createState() => _EcranOuvertureState();
}

class _EcranOuvertureState extends State<EcranOuverture> with TickerProviderStateMixin {
  /// Arrivée du bus, de la gauche jusqu'au centre.
  late final AnimationController _arrivee = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  /// Défilement de la route et léger rebond du bus, en boucle.
  late final AnimationController _route = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..repeat();

  /// Départ du bus, du centre vers la droite.
  late final AnimationController _depart = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  /// Le bus reste au moins ce temps au centre, pour qu'on ait le temps de le voir.
  static const Duration _pauseMinimum = Duration(milliseconds: 1200);
  bool _pauseFaite = false;

  @override
  void initState() {
    super.initState();
    _arrivee.forward().then((_) async {
      await Future<void>.delayed(_pauseMinimum);
      if (!mounted) return;
      _pauseFaite = true;
      _repartirSiPossible();
    });
    _depart.addStatusListener((statut) {
      if (statut == AnimationStatus.completed) widget.onTermine();
    });
  }

  @override
  void didUpdateWidget(EcranOuverture ancien) {
    super.didUpdateWidget(ancien);
    _repartirSiPossible();
  }

  void _repartirSiPossible() {
    if (widget.pret && _pauseFaite && !_depart.isAnimating && !_depart.isCompleted) {
      _depart.forward();
    }
  }

  @override
  void dispose() {
    _arrivee.dispose();
    _route.dispose();
    _depart.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bleuNuit,
      body: LayoutBuilder(
        builder: (context, contraintes) {
          final largeur = contraintes.maxWidth;
          final largeurBus = math.min(largeur * 0.6, 260.0);
          final hauteurBus = largeurBus * 313 / 553; // proportions de assets/bus.png

          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: largeur,
                  height: hauteurBus + 40,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_arrivee, _route, _depart]),
                    builder: (context, _) {
                      // Position horizontale du bus : hors écran à gauche → centre → hors écran à droite.
                      final centre = (largeur - largeurBus) / 2;
                      final arrivee = Curves.easeOutCubic.transform(_arrivee.value);
                      final depart = Curves.easeInCubic.transform(_depart.value);
                      final x =
                          -largeurBus +
                          (centre + largeurBus) * arrivee +
                          (largeur - centre) * depart;
                      // Petit rebond, comme sur une route pavée.
                      final rebond = math.sin(_route.value * 2 * math.pi).abs() * 3;

                      return Stack(
                        children: [
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 28,
                            child: CustomPaint(painter: _Route(_route.value)),
                          ),
                          Positioned(
                            left: x,
                            bottom: 18 + rebond,
                            child: Image.asset(
                              'assets/bus.png',
                              width: largeurBus,
                              height: hauteurBus,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
                const SizedBox(height: 32),
                FadeTransition(
                  opacity: CurvedAnimation(parent: _arrivee, curve: const Interval(0.5, 1)),
                  child: Column(
                    children: [
                      const Text(
                        'Tokpa-Tokpa',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 34,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        widget.pret ? 'C\'est parti !' : 'Vos bus en temps réel…',
                        style: const TextStyle(color: vertLogo, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Route grise avec des tirets blancs qui défilent vers la gauche :
/// on a l'impression que le bus avance.
class _Route extends CustomPainter {
  _Route(this.avancement);

  /// Entre 0 et 1, en boucle.
  final double avancement;

  static const double _tiret = 26;
  static const double _espace = 18;

  @override
  void paint(Canvas canvas, Size taille) {
    canvas.drawRect(Offset.zero & taille, Paint()..color = const Color(0xFF22355A));
    final peinture = Paint()
      ..color = Colors.white.withValues(alpha: 0.8)
      ..strokeWidth = 3;
    final y = taille.height / 2;
    final pas = _tiret + _espace;
    for (var x = -avancement * pas; x < taille.width; x += pas) {
      canvas.drawLine(Offset(x, y), Offset(x + _tiret, y), peinture);
    }
  }

  @override
  bool shouldRepaint(_Route ancienne) => ancienne.avancement != avancement;
}
