import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tokpa_tokpa/services/favoris_service.dart';

void main() {
  test('ajouter puis retirer un favori', () async {
    SharedPreferences.setMockInitialValues({});
    final service = FavorisService.instance;
    await service.charger();
    await service.basculer('zongo');
    expect(service.estFavori('zongo'), isTrue);
    await service.basculer('zongo');
    expect(service.estFavori('zongo'), isFalse);
  });
}