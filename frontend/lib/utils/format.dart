/// Vitesse utilisée quand le bus est à l'arrêt ou que sa vitesse est inconnue :
/// environ 20 km/h, une moyenne réaliste en ville.
const double vitesseMoyenneBus = 5.5;

/// Vitesse de marche d'un piéton : environ 4,5 km/h.
const double vitesseMarche = 1.25;

/// Temps nécessaire pour parcourir [metres] à [vitesse] (en m/s).
Duration dureeTrajet(double metres, double vitesse) {
  final v = vitesse < 1 ? vitesseMoyenneBus : vitesse;
  return Duration(seconds: (metres / v).round());
}

/// « 350 m » ou « 1,2 km ».
String formatDistance(double metres) {
  if (metres < 1000) {
    final arrondi = (metres / 10).round() * 10;
    return '$arrondi m';
  }
  return '${(metres / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}

/// « moins d'1 min », « 7 min » ou « 1 h 05 ».
String formatDuree(Duration duree) {
  final minutes = (duree.inSeconds / 60).round();
  if (minutes < 1) return "moins d'1 min";
  if (minutes < 60) return '$minutes min';
  final heures = minutes ~/ 60;
  final reste = (minutes % 60).toString().padLeft(2, '0');
  return '$heures h $reste';
}

/// « 300 FCFA » ou « 1 500 FCFA ».
String formatPrix(int fcfa) {
  final chiffres = fcfa.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < chiffres.length; i++) {
    if (i > 0 && (chiffres.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(chiffres[i]);
  }
  return '$buffer FCFA';
}
