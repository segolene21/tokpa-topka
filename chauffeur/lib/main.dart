import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const ChauffeurApp());

// Adresse de l'API. Sur un vrai téléphone, remplace par l'IP de ton PC
// (ex. http://192.168.1.20:8000). Tu peux aussi la changer dans l'appli.
const String apiParDefaut = 'http://127.0.0.1:8000';

// ---------------------------------------------------------------------------
// Données
// ---------------------------------------------------------------------------

/// Un bus de la flotte (fourni par l'API : GET /flotte).
class Bus {
  final String id;
  final String immatriculation;
  final String ligneId;
  const Bus(this.id, this.immatriculation, this.ligneId);

  factory Bus.fromJson(Map<String, dynamic> j) => Bus(
        j['id'] as String,
        j['immatriculation'] as String,
        j['ligne_id'] as String,
      );
}

class Ligne {
  final String id;
  final String numero;
  final String nom;
  final int tarif;
  final Color couleur;

  const Ligne({
    required this.id,
    required this.numero,
    required this.nom,
    required this.tarif,
    required this.couleur,
  });

  factory Ligne.fromJson(Map<String, dynamic> j) => Ligne(
        id: j['id'] as String,
        numero: j['numero'].toString(),
        nom: j['nom'] as String,
        tarif: (j['tarif'] as num).toInt(),
        couleur: _couleurDepuisHex(j['couleur'] as String),
      );

  /// « Marché Dantokpa ⇄ Carrefour Godomey » -> [départ, terminus]
  List<String> get extremites =>
      nom.split('⇄').map((s) => s.trim()).toList();
}

Color _couleurDepuisHex(String hex) =>
    Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));

enum SensBus { aller, retour }

String _nettoyerUrl(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');

String _heure(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

// ---------------------------------------------------------------------------
// Application
// ---------------------------------------------------------------------------

class ChauffeurApp extends StatelessWidget {
  const ChauffeurApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tokpa-Tokpa Chauffeur',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1E88E5)),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade300),
          ),
        ),
      ),
      home: const AccueilPage(),
    );
  }
}

// ---------------------------------------------------------------------------
// Écran 1 : choisir sa ligne et son bus
// ---------------------------------------------------------------------------

class AccueilPage extends StatefulWidget {
  const AccueilPage({super.key});

  @override
  State<AccueilPage> createState() => _AccueilPageState();
}

class _AccueilPageState extends State<AccueilPage> {
  final _apiCtrl = TextEditingController(text: apiParDefaut);
  late Future<List<Ligne>> _lignes;
  Ligne? _ligne;
  Bus? _bus;
  List<Bus> _flotte = [];

  @override
  void initState() {
    super.initState();
    _lignes = _charger();
  }

  @override
  void dispose() {
    _apiCtrl.dispose();
    super.dispose();
  }

  /// Charge les lignes (GET /lignes) et les bus (GET /flotte).
  Future<List<Ligne>> _charger() async {
    final url = _nettoyerUrl(_apiCtrl.text);
    final reponses = await Future.wait([
      http.get(Uri.parse('$url/lignes')),
      http.get(Uri.parse('$url/flotte')),
    ]).timeout(const Duration(seconds: 6));
    for (final r in reponses) {
      if (r.statusCode != 200) {
        throw Exception('Le serveur a répondu ${r.statusCode}');
      }
    }
    final lignes = jsonDecode(utf8.decode(reponses[0].bodyBytes)) as List;
    final flotte = jsonDecode(utf8.decode(reponses[1].bodyBytes)) as List;
    _flotte = flotte
        .map((e) => Bus.fromJson(e as Map<String, dynamic>))
        .toList();
    return lignes
        .map((e) => Ligne.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  void _recharger() {
    setState(() {
      _ligne = null;
      _bus = null;
      _lignes = _charger();
    });
  }

  void _continuer() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ServicePage(
        api: _nettoyerUrl(_apiCtrl.text),
        ligne: _ligne!,
        bus: _bus!,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busDeLaLigne = _ligne == null
        ? <Bus>[]
        : _flotte.where((b) => b.ligneId == _ligne!.id).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Tokpa-Tokpa · Chauffeur'),
        backgroundColor: theme.colorScheme.primaryContainer,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Serveur', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          TextField(
            controller: _apiCtrl,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              isDense: true,
              suffixIcon: IconButton(
                tooltip: 'Recharger les lignes',
                icon: const Icon(Icons.refresh),
                onPressed: _recharger,
              ),
            ),
            onSubmitted: (_) => _recharger(),
          ),
          const SizedBox(height: 24),
          Text('1. Choisis ta ligne', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          FutureBuilder<List<Ligne>>(
            future: _lignes,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snap.hasError) {
                return Card(
                  color: theme.colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Impossible de joindre le serveur. Vérifie que l'API "
                          "est lancée et à jour, et que l'adresse est correcte.",
                        ),
                        const SizedBox(height: 8),
                        FilledButton.tonalIcon(
                          onPressed: _recharger,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                );
              }
              return Column(
                children: [
                  for (final l in snap.data!)
                    _CarteLigne(
                      ligne: l,
                      choisie: _ligne?.id == l.id,
                      onTap: () => setState(() {
                        _ligne = l;
                        _bus = null;
                      }),
                    ),
                ],
              );
            },
          ),
          if (_ligne != null) ...[
            const SizedBox(height: 24),
            Text('2. Choisis ton bus', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            if (busDeLaLigne.isEmpty)
              const Text('Aucun bus n\'est affecté à cette ligne.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in busDeLaLigne)
                    ChoiceChip(
                      avatar: const Icon(Icons.directions_bus, size: 18),
                      label: Text(b.immatriculation),
                      selected: _bus?.id == b.id,
                      onSelected: (_) => setState(() => _bus = b),
                    ),
                ],
              ),
          ],
          const SizedBox(height: 32),
          FilledButton.icon(
            onPressed: (_ligne != null && _bus != null) ? _continuer : null,
            icon: const Icon(Icons.arrow_forward),
            label: const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text('Continuer', style: TextStyle(fontSize: 16)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CarteLigne extends StatelessWidget {
  final Ligne ligne;
  final bool choisie;
  final VoidCallback onTap;

  const _CarteLigne({
    required this.ligne,
    required this.choisie,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: choisie ? ligne.couleur : Colors.grey.shade300,
          width: choisie ? 2.5 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: ligne.couleur,
                radius: 22,
                child: Text(
                  ligne.numero,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ligne.nom,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text('${ligne.tarif} FCFA'),
                  ],
                ),
              ),
              if (choisie) Icon(Icons.check_circle, color: ligne.couleur),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Écran 2 : le service (GPS + envoi de la position)
// ---------------------------------------------------------------------------

class ServicePage extends StatefulWidget {
  final String api;
  final Ligne ligne;
  final Bus bus;

  const ServicePage({
    super.key,
    required this.api,
    required this.ligne,
    required this.bus,
  });

  @override
  State<ServicePage> createState() => _ServicePageState();
}

class _ServicePageState extends State<ServicePage> {
  SensBus _sens = SensBus.aller;
  bool _enService = false;
  bool _envoiEnCours = false;
  Timer? _timer;

  int _envois = 0;
  DateTime? _dernierEnvoi;
  double? _lat;
  double? _lng;
  double? _vitesseKmh;
  String? _erreur;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<bool> _verifierGps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      setState(() => _erreur =
          'Le GPS est désactivé. Active la localisation du téléphone.');
      return false;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      setState(() => _erreur =
          "Permission refusée. L'appli a besoin de ta position pour fonctionner.");
      return false;
    }
    if (permission == LocationPermission.deniedForever) {
      setState(() => _erreur =
          "Permission bloquée. Autorise la localisation dans les réglages de l'appli.");
      return false;
    }
    return true;
  }

  Future<void> _demarrer() async {
    setState(() => _erreur = null);
    if (!await _verifierGps()) return;
    setState(() => _enService = true);
    _envoyer();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _envoyer());
  }

  void _arreter() {
    _timer?.cancel();
    setState(() => _enService = false);
  }

  Future<void> _envoyer() async {
    if (_envoiEnCours) return;
    _envoiEnCours = true;
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      final vitesse = (p.speed.isFinite && p.speed >= 0) ? p.speed : null;

      final reponse = await http
          .post(
            Uri.parse('${widget.api}/bus/${widget.bus.id}/position'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'lat': p.latitude,
              'lng': p.longitude,
              'sens': _sens.name,
              if (vitesse != null) 'vitesse': vitesse,
            }),
          )
          .timeout(const Duration(seconds: 5));

      if (!mounted || !_enService) return;
      if (reponse.statusCode >= 200 && reponse.statusCode < 300) {
        setState(() {
          _envois++;
          _dernierEnvoi = DateTime.now();
          _lat = p.latitude;
          _lng = p.longitude;
          _vitesseKmh = vitesse == null ? null : vitesse * 3.6;
          _erreur = null;
        });
      } else {
        setState(() => _erreur =
            'Le serveur a refusé la position (code ${reponse.statusCode}).');
      }
    } on TimeoutException {
      if (mounted) {
        setState(() => _erreur =
            'Délai dépassé : signal GPS faible ou réseau lent. Nouvel essai en cours…');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erreur =
            "Envoi impossible. Vérifie ta connexion et l'adresse du serveur.");
      }
    } finally {
      _envoiEnCours = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ligne = widget.ligne;
    final ext = ligne.extremites;
    final depart = ext.first;
    final terminus = ext.last;

    final Color couleurStatut;
    final String texteStatut;
    if (!_enService) {
      couleurStatut = Colors.grey;
      texteStatut = 'Hors service';
    } else if (_erreur != null) {
      couleurStatut = Colors.orange;
      texteStatut = 'En service · problème de connexion';
    } else if (_envois == 0) {
      couleurStatut = Colors.orange;
      texteStatut = 'Recherche du signal GPS…';
    } else {
      couleurStatut = Colors.green;
      texteStatut = 'En service · position envoyée';
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: ligne.couleur,
        foregroundColor: Colors.white,
        title: Text('Ligne ${ligne.numero} · ${widget.bus.immatriculation}'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Je roule vers :', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<SensBus>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: SensBus.aller,
                  label: Text(terminus, textAlign: TextAlign.center),
                  icon: const Icon(Icons.arrow_forward),
                ),
                ButtonSegment(
                  value: SensBus.retour,
                  label: Text(depart, textAlign: TextAlign.center),
                  icon: const Icon(Icons.arrow_back),
                ),
              ],
              selected: {_sens},
              onSelectionChanged: (s) => setState(() => _sens = s.first),
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 76,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor:
                    _enService ? Colors.red.shade700 : Colors.green.shade700,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
              onPressed: _enService ? _arreter : _demarrer,
              icon: Icon(
                _enService ? Icons.stop_circle : Icons.play_circle,
                size: 32,
              ),
              label: Text(
                _enService ? 'ARRÊTER LE SERVICE' : 'DÉMARRER LE SERVICE',
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.circle, size: 14, color: couleurStatut),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          texteStatut,
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _Ligne('Dernier envoi',
                      _dernierEnvoi == null ? '—' : _heure(_dernierEnvoi!)),
                  _Ligne('Positions envoyées', '$_envois'),
                  _Ligne(
                      'Vitesse',
                      _vitesseKmh == null
                          ? '—'
                          : '${_vitesseKmh!.toStringAsFixed(0)} km/h'),
                  _Ligne(
                      'Position',
                      _lat == null
                          ? '—'
                          : '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}'),
                ],
              ),
            ),
          ),
          if (_erreur != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: theme.colorScheme.onErrorContainer),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _erreur!,
                      style:
                          TextStyle(color: theme.colorScheme.onErrorContainer),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Ligne extends StatelessWidget {
  final String label;
  final String valeur;
  const _Ligne(this.label, this.valeur);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade700)),
          Text(valeur, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}