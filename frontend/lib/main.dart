import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'services/favoris_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FavorisService.instance.charger();
  runApp(const TokpaTokpaApp());
}