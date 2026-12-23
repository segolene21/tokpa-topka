import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

void main() => runApp(const ChauffeurApp());

// Couleurs de Tokpa-Tokpa, les mêmes que dans l'appli client.
const Color vertTokpa = Color(0xFF00843D);
const Color bleuNuit = Color(0xFF0E2243);
const Color vertLogo = Color(0xFF1FD8A0);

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
  List<String> get extremites => nom.split('⇄').map((s) => s.trim()).toList();
}

Color _couleurDepuisHex(String hex) =>
    Color(int.parse('FF${hex.replaceAll('#', '')}', radix: 16));

enum SensBus { aller, retour }

String _nettoyerUrl(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');

/// Chauffeur connecté : adresse de l'API, jeton et nom.
class Session {
  final String api;
  final String jeton;
  final String nom;
  const Session({required this.api, required this.jeton, required this.nom});

  Map<String, String> get entetes => {
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $jeton',
  };
}

/// Revient à l'écran de connexion en fermant tous les autres écrans.
void _seDeconnecter(BuildContext context) {
  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => const ConnexionPage()),
    (_) => false,
  );
}

/// « 300 FCFA » ou « 1 500 FCFA », comme dans l'appli client.
String _prix(int fcfa) {
  final chiffres = fcfa.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < chiffres.length; i++) {
    if (i > 0 && (chiffres.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(chiffres[i]);
  }
  return '$buffer FCFA';
}

/// Titre des barres du haut : le bus du logo et le nom de l'appli.
class _TitreTokpa extends StatelessWidget {
  const _TitreTokpa();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Image.asset('assets/bus.png', height: 26),
        const SizedBox(width: 10),
        const Text('Tokpa-Tokpa Chauffeur'),
      ],
    );
  }
}

/// Pastille carrée avec le numéro de la ligne, comme dans l'appli client.
class _BadgeLigne extends StatelessWidget {
  final Ligne ligne;
  final double taille;
  const _BadgeLigne(this.ligne, {this.taille = 32});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: taille,
      height: taille,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ligne.couleur,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        ligne.numero,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: taille * 0.5,
        ),
      ),
    );
  }
}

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
      theme: ThemeData(colorSchemeSeed: vertTokpa),
      home: const ConnexionPage(),
    );
  }
}

// ---------------------------------------------------------------------------
// Écran 1 : connexion du chauffeur
// ---------------------------------------------------------------------------

class ConnexionPage extends StatefulWidget {
  const ConnexionPage({super.key});

  @override
  State<ConnexionPage> createState() => _ConnexionPageState();
}

class _ConnexionPageState extends State<ConnexionPage> {
  final _apiCtrl = TextEditingController(text: apiParDefaut);
  final _identifiantCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _enCours = false;
  String? _erreur;

  @override
  void dispose() {
    _apiCtrl.dispose();
    _identifiantCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _connecter() async {
    final api = _nettoyerUrl(_apiCtrl.text);
    final identifiant = _identifiantCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    if (identifiant.isEmpty || code.isEmpty) {
      setState(() => _erreur = 'Saisis ton identifiant et ton code.');
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    try {
      final reponse = await http
          .post(
            Uri.parse('$api/chauffeurs/connexion'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'identifiant': identifiant, 'code': code}),
          )
          .timeout(const Duration(seconds: 6));
      if (!mounted) return;
      if (reponse.statusCode == 200) {
        final corps =
            jsonDecode(utf8.decode(reponse.bodyBytes)) as Map<String, dynamic>;
        final session = Session(
          api: api,
          jeton: corps['jeton'] as String,
          nom: corps['nom'] as String,
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => AccueilPage(session: session)),
        );
        return;
      }
      setState(
        () => _erreur = reponse.statusCode == 401
            ? 'Identifiant ou code incorrect.'
            : 'Le serveur a répondu ${reponse.statusCode}.',
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _erreur = "Impossible de joindre le serveur. Vérifie l'adresse et ta connexion.",
        );
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Bandeau aux couleurs du logo, comme l'ouverture de l'appli client.
          Container(
            color: bleuNuit,
            padding: EdgeInsets.fromLTRB(
              24,
              MediaQuery.paddingOf(context).top + 40,
              24,
              32,
            ),
            child: Column(
              children: [
                Image.asset('assets/bus.png', width: 180),
                const SizedBox(height: 20),
                const Text(
                  'Tokpa-Tokpa',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Espace chauffeur',
                  style: TextStyle(color: vertLogo, fontSize: 16),
                ),
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(16), child: _formulaire(theme)),
        ],
      ),
    );
  }

  Widget _formulaire(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Text(
          'Connexion du chauffeur',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge,
        ),
        const SizedBox(height: 4),
        const Text(
          "Utilise l'identifiant et le code personnel donnés par l'exploitant.",
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _identifiantCtrl,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          decoration: const InputDecoration(
            labelText: 'Identifiant',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.person_outline),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _codeCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Code personnel',
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.lock_outline),
          ),
          onSubmitted: (_) => _connecter(),
        ),
        const SizedBox(height: 12),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Serveur'),
          children: [
            TextField(
              controller: _apiCtrl,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
        ),
        if (_erreur != null) ...[
          const SizedBox(height: 8),
          Text(_erreur!, style: TextStyle(color: theme.colorScheme.error)),
        ],
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: _enCours ? null : _connecter,
          icon: _enCours
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.login),
          label: const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Text('Se connecter', style: TextStyle(fontSize: 16)),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Écran 2 : choisir sa ligne et son bus
// ---------------------------------------------------------------------------

class AccueilPage extends StatefulWidget {
  final Session session;
  const AccueilPage({super.key, required this.session});

  @override
  State<AccueilPage> createState() => _AccueilPageState();
}

class _AccueilPageState extends State<AccueilPage> {
  late Future<List<Ligne>> _lignes;
  Ligne? _ligne;
  Bus? _bus;
  List<Bus> _flotte = [];

  @override
  void initState() {
    super.initState();
    _lignes = _charger();
  }

  /// Charge les lignes (GET /lignes) et les bus (GET /flotte).
  Future<List<Ligne>> _charger() async {
    final url = widget.session.api;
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
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            ServicePage(session: widget.session, ligne: _ligne!, bus: _bus!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busDeLaLigne = _ligne == null
        ? <Bus>[]
        : _flotte.where((b) => b.ligneId == _ligne!.id).toList();

    return Scaffold(
      appBar: AppBar(
        title: const _TitreTokpa(),
        actions: [
          IconButton(
            tooltip: 'Recharger les lignes',
            icon: const Icon(Icons.refresh),
            onPressed: _recharger,
          ),
          IconButton(
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout),
            onPressed: () => _seDeconnecter(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              const Icon(Icons.verified_user, color: vertTokpa, size: 20),
              const SizedBox(width: 8),
              Text(
                'Connecté : ${widget.session.nom}',
                style: theme.textTheme.titleSmall,
              ),
            ],
          ),
          const SizedBox(height: 20),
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
    // Même carte que la liste « Lignes et tarifs » de l'appli client ;
    // la ligne choisie est entourée de sa couleur.
    return Card(
      shape: choisie
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: ligne.couleur, width: 2.5),
            )
          : null,
      child: ListTile(
        leading: _BadgeLigne(ligne, taille: 40),
        title: Text(ligne.nom),
        subtitle: Text(_prix(ligne.tarif)),
        trailing: choisie
            ? Icon(Icons.check_circle, color: ligne.couleur)
            : null,
        onTap: onTap,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Écran 3 : le service (GPS + envoi de la position)
// ---------------------------------------------------------------------------

class ServicePage extends StatefulWidget {
  final Session session;
  final Ligne ligne;
  final Bus bus;

  const ServicePage({
    super.key,
    required this.session,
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
  bool _sessionExpiree = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<bool> _verifierGps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      setState(
        () => _erreur =
            'Le GPS est désactivé. Active la localisation du téléphone.',
      );
      return false;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      setState(
        () => _erreur = "Permission refusée. L'appli a besoin de ta position pour fonctionner.",
      );
      return false;
    }
    if (permission == LocationPermission.deniedForever) {
      setState(
        () => _erreur = "Permission bloquée. Autorise la localisation dans les réglages de l'appli.",
      );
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
            Uri.parse('${widget.session.api}/bus/${widget.bus.id}/position'),
            headers: widget.session.entetes,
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
      } else if (reponse.statusCode == 401) {
        // Jeton refusé (par exemple après un redémarrage de l'API).
        _timer?.cancel();
        setState(() {
          _enService = false;
          _sessionExpiree = true;
          _erreur =
              'Ta session a expiré. Reconnecte-toi pour reprendre le service.';
        });
      } else {
        setState(
          () => _erreur =
              'Le serveur a refusé la position (code ${reponse.statusCode}).',
        );
      }
    } on TimeoutException {
      if (mounted) {
        setState(
          () => _erreur = 'Délai dépassé : signal GPS faible ou réseau lent. Nouvel essai en cours…',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _erreur =
              "Envoi impossible. Vérifie ta connexion et l'adresse du serveur.",
        );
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
      couleurStatut = vertTokpa;
      texteStatut = 'En service · position envoyée';
    }

    return Scaffold(
      // Comme l'écran d'une ligne dans l'appli client : la pastille puis le nom.
      appBar: AppBar(
        title: Row(
          children: [
            _BadgeLigne(ligne),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Ligne ${ligne.numero} · ${widget.bus.immatriculation}',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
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
                backgroundColor: _enService ? Colors.red.shade700 : vertTokpa,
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
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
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
                  _Ligne(
                    'Dernier envoi',
                    _dernierEnvoi == null ? '—' : _heure(_dernierEnvoi!),
                  ),
                  _Ligne('Positions envoyées', '$_envois'),
                  _Ligne(
                    'Vitesse',
                    _vitesseKmh == null
                        ? '—'
                        : '${_vitesseKmh!.toStringAsFixed(0)} km/h',
                  ),
                  _Ligne(
                    'Position',
                    _lat == null
                        ? '—'
                        : '${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}',
                  ),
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
                  Icon(
                    Icons.warning_amber_rounded,
                    color: theme.colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _erreur!,
                      style: TextStyle(
                        color: theme.colorScheme.onErrorContainer,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_sessionExpiree) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => _seDeconnecter(context),
                icon: const Icon(Icons.login),
                label: const Text('Se reconnecter'),
              ),
            ],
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
