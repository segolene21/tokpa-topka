import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tokpa_tokpa/screens/ecran_ouverture.dart';

/// Affiche l'écran d'ouverture, avec la possibilité de le passer à « prêt ».
class _Hote extends StatefulWidget {
  const _Hote({required this.onTermine});
  final VoidCallback onTermine;

  @override
  State<_Hote> createState() => _HoteState();
}

class _HoteState extends State<_Hote> {
  bool pret = false;

  void marquerPret() => setState(() => pret = true);

  @override
  Widget build(BuildContext context) =>
      MaterialApp(home: EcranOuverture(pret: pret, onTermine: widget.onTermine));
}

void main() {
  testWidgets('le bus attend les données puis repart', (tester) async {
    var termine = false;
    await tester.pumpWidget(_Hote(onTermine: () => termine = true));

    expect(find.text('Tokpa-Tokpa'), findsOneWidget);
    expect(find.text('Vos bus en temps réel…'), findsOneWidget);

    // Arrivée du bus et pause au centre : les données ne sont pas encore là.
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    expect(termine, isFalse);

    // Les données arrivent : le bus repart, puis l'écran se termine.
    tester.state<_HoteState>(find.byType(_Hote)).marquerPret();
    await tester.pump();
    expect(find.text('C\'est parti !'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(termine, isTrue);
  });
}
