import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:tokpa_tokpa/models/ligne.dart';
import 'package:tokpa_tokpa/utils/circuit.dart';

void main() {
  // Trois arrêts alignés : A → B → C.
  const positions = {
    'A': LatLng(6.36, 2.40),
    'B': LatLng(6.36, 2.41),
    'C': LatLng(6.36, 2.42),
  };
  final circuit = Circuit(['A', 'B', 'C'], (id) => positions[id]!);
  final ab = distanceEntre(positions['A']!, positions['B']!);

  test('le circuit fait l\'aller puis le retour', () {
    expect(circuit.sequence, ['A', 'B', 'C', 'B', 'A']);
    expect(circuit.longueur, closeTo(4 * ab, 1));
  });

  test('le sens dépend de la progression', () {
    expect(circuit.sensA(ab), Sens.aller);
    expect(circuit.sensA(3 * ab), Sens.retour);
  });

  test('un bus au départ atteint B après une distance AB', () {
    final passage = circuit.prochainPassage('B', 0)!;
    expect(passage.distance, closeTo(ab, 1));
    expect(passage.sens, Sens.aller);
  });

  test('un bus déjà passé à B à l\'aller y repasse au retour', () {
    final passage = circuit.prochainPassage('B', 1.5 * ab)!;
    expect(passage.distance, closeTo(1.5 * ab, 1));
    expect(passage.sens, Sens.retour);
  });

  test('on peut demander uniquement les passages dans un sens', () {
    final passage = circuit.prochainPassage('B', 1.5 * ab, sens: Sens.aller)!;
    expect(passage.distance, closeTo(3.5 * ab, 1));
  });

  test('un arrêt absent de la ligne ne donne aucun passage', () {
    expect(circuit.prochainPassage('Z', 0), isNull);
  });

  test('la position est interpolée entre deux arrêts', () {
    final milieu = circuit.pointA(ab / 2);
    expect(milieu.longitude, closeTo(2.405, 0.0001));
  });
}
