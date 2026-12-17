import 'package:flutter_test/flutter_test.dart';
import 'package:tokpa_tokpa/utils/format.dart';

void main() {
  test('formatDistance', () {
    expect(formatDistance(347), '350 m');
    expect(formatDistance(1234), '1,2 km');
  });

  test('formatDuree', () {
    expect(formatDuree(const Duration(seconds: 20)), "moins d'1 min");
    expect(formatDuree(const Duration(minutes: 7)), '7 min');
    expect(formatDuree(const Duration(minutes: 65)), '1 h 05');
  });

  test('formatPrix', () {
    expect(formatPrix(300), '300 FCFA');
    expect(formatPrix(1500), '1\u00A0500 FCFA');
  });

  test('dureeTrajet utilise la vitesse moyenne quand le bus est arrêté', () {
    expect(dureeTrajet(550, 0), const Duration(seconds: 100));
  });
}
