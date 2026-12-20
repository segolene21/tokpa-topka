import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Arrêts favoris du client, enregistrés sur le téléphone.
class FavorisService {
  FavorisService._();
  static final FavorisService instance = FavorisService._();

  static const _cle = 'arrets_favoris';

  /// Identifiants des arrêts favoris. Les écrans l'écoutent pour se mettre à jour.
  final ValueNotifier<Set<String>> favoris = ValueNotifier(<String>{});

  Future<void> charger() async {
    final prefs = await SharedPreferences.getInstance();
    favoris.value = (prefs.getStringList(_cle) ?? const []).toSet();
  }

  bool estFavori(String arretId) => favoris.value.contains(arretId);

  Future<void> basculer(String arretId) async {
    final nouveaux = {...favoris.value};
    if (!nouveaux.remove(arretId)) nouveaux.add(arretId);
    favoris.value = nouveaux;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_cle, nouveaux.toList());
  }
}