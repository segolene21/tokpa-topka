import 'dart:async';
import 'dart:convert';

import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ce que l'appli retient d'une fois sur l'autre : adresse du serveur,
/// identifiant, dernière ligne, dernier bus et dernier sens.
/// Le code personnel, lui, n'est jamais enregistré.
late final SharedPreferences memoire;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  memoire = await SharedPreferences.getInstance();
  runApp(const ChauffeurApp());
}

// Adresse de l'API. Sur un vrai téléphone, remplace par l'IP de ton PC
// (ex. http://192.168.1.20:8000). Tu peux aussi la changer dans l'appli,
// avec le bouton Réglages de l'écran de connexion.
const String apiParDefaut = 'http://127.0.0.1:8000';

// Clés de ce que l'appli retient.
const String _cleApi = 'api';
const String _cleIdentifiant = 'identifiant';
const String _cleLigne = 'derniere_ligne';
const String _cleBus = 'dernier_bus';
const String _cleSens = 'dernier_sens';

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

  /// Arrêt vers lequel roule le bus dans ce sens.
  String destination(SensBus sens) =>
      sens == SensBus.aller ? extremites.last : extremites.first;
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

String _heure(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// Grand bouton plein, facile à toucher.
class _GrosBouton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget icone;
  final String texte;
  final Color? couleur;
  final double hauteur;

  const _GrosBouton({
    required this.onPressed,
    required this.icone,
    required this.texte,
    this.couleur,
    this.hauteur = 56,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: hauteur,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: couleur,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: onPressed,
        icon: icone,
        label: Text(
          texte,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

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
  // L'identifiant est pré-rempli : le chauffeur n'a plus que son code à taper.
  final _identifiantCtrl = TextEditingController(
    text: memoire.getString(_cleIdentifiant) ?? '',
  );
  final _codeCtrl = TextEditingController();
  bool _enCours = false;
  String? _erreur;

  String get _api => memoire.getString(_cleApi) ?? apiParDefaut;

  @override
  void dispose() {
    _identifiantCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _connecter() async {
    final identifiant = _identifiantCtrl.text.trim();
    final code = _codeCtrl.text.trim();
    if (identifiant.isEmpty || code.isEmpty) {
      setState(() => _erreur = 'Tape ton identifiant et ton code.');
      return;
    }
    setState(() {
      _enCours = true;
      _erreur = null;
    });
    final api = _api;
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
        await memoire.setString(_cleIdentifiant, identifiant);
        if (!mounted) return;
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
            ? 'Identifiant ou code faux. Réessaie.'
            : 'Le service ne répond pas. Réessaie plus tard.',
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _erreur = 'Pas de réseau. Vérifie ta connexion internet.',
        );
      }
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  /// Réglage réservé à l'installation : l'adresse du serveur.
  Future<void> _reglages() async {
    final ctrl = TextEditingController(text: _api);
    final adresse = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Adresse du serveur'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (adresse != null && adresse.trim().isNotEmpty) {
      await memoire.setString(_cleApi, _nettoyerUrl(adresse));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final identifiantConnu = _identifiantCtrl.text.isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tokpa-Tokpa · Chauffeur'),
        backgroundColor: theme.colorScheme.primaryContainer,
        actions: [
          IconButton(
            tooltip: 'Réglages',
            icon: const Icon(Icons.settings_outlined),
            onPressed: _reglages,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const SizedBox(height: 8),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset('assets/logo.png', width: 96, height: 96),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Bonjour !',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            identifiantConnu
                ? 'Tape ton code pour commencer.'
                : 'Tape ton identifiant et ton code pour commencer.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _identifiantCtrl,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            style: const TextStyle(fontSize: 18),
            decoration: const InputDecoration(
              labelText: 'Mon identifiant',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person_outline),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _codeCtrl,
            autofocus: identifiantConnu,
            obscureText: true,
            keyboardType: TextInputType.number,
            style: const TextStyle(fontSize: 18),
            decoration: const InputDecoration(
              labelText: 'Mon code',
              hintText: '6 chiffres',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.lock_outline),
            ),
            onSubmitted: (_) => _connecter(),
          ),
          if (_erreur != null) ...[
            const SizedBox(height: 12),
            Text(
              _erreur!,
              style: TextStyle(color: theme.colorScheme.error, fontSize: 16),
            ),
          ],
          const SizedBox(height: 24),
          _GrosBouton(
            onPressed: _enCours ? null : _connecter,
            icone: _enCours
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.login),
            texte: 'Me connecter',
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Écran 2 : reprendre son bus, ou choisir sa ligne et son bus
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

  void _ouvrirService(
    Ligne ligne,
    Bus bus, {
    SensBus sens = SensBus.aller,
    bool demarrer = false,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ServicePage(
          session: widget.session,
          ligne: ligne,
          bus: bus,
          sens: sens,
          demarrerTout: demarrer,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text('Bonjour, ${widget.session.nom}'),
        backgroundColor: theme.colorScheme.primaryContainer,
        actions: [
          IconButton(
            tooltip: 'Me déconnecter',
            icon: const Icon(Icons.logout),
            onPressed: () => _seDeconnecter(context),
          ),
        ],
      ),
      body: FutureBuilder<List<Ligne>>(
        future: _lignes,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return _ErreurReseau(onReessayer: _recharger);
          }
          return _contenu(theme, snap.data!);
        },
      ),
    );
  }

  Widget _contenu(ThemeData theme, List<Ligne> lignes) {
    // Le bus de la dernière fois, s'il existe toujours.
    Ligne? ligneConnue;
    Bus? busConnu;
    final idLigne = memoire.getString(_cleLigne);
    final idBus = memoire.getString(_cleBus);
    for (final l in lignes) {
      if (l.id == idLigne) ligneConnue = l;
    }
    for (final b in _flotte) {
      if (b.id == idBus && b.ligneId == idLigne) busConnu = b;
    }
    final sensConnu = memoire.getString(_cleSens) == SensBus.retour.name
        ? SensBus.retour
        : SensBus.aller;

    final busDeLaLigne = _ligne == null
        ? <Bus>[]
        : _flotte.where((b) => b.ligneId == _ligne!.id).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (ligneConnue != null && busConnu != null) ...[
          _CarteReprise(
            ligne: ligneConnue,
            bus: busConnu,
            sens: sensConnu,
            onDemarrer: () => _ouvrirService(
              ligneConnue!,
              busConnu!,
              sens: sensConnu,
              demarrer: true,
            ),
          ),
          const SizedBox(height: 28),
          Text('Ou change de ligne :', style: theme.textTheme.titleMedium),
        ] else
          Text('1. Choisis ta ligne', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final l in lignes)
          _CarteLigne(
            ligne: l,
            choisie: _ligne?.id == l.id,
            onTap: () => setState(() {
              _ligne = l;
              _bus = null;
            }),
          ),
        if (_ligne != null) ...[
          const SizedBox(height: 20),
          Text('2. Choisis ton bus', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          if (busDeLaLigne.isEmpty)
            const Text('Pas de bus sur cette ligne.')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final b in busDeLaLigne)
                  ChoiceChip(
                    avatar: const Icon(Icons.directions_bus, size: 18),
                    label: Text(
                      b.immatriculation,
                      style: const TextStyle(fontSize: 16),
                    ),
                    selected: _bus?.id == b.id,
                    onSelected: (_) => setState(() => _bus = b),
                  ),
              ],
            ),
          const SizedBox(height: 24),
          _GrosBouton(
            onPressed: _bus != null
                ? () => _ouvrirService(_ligne!, _bus!)
                : null,
            icone: const Icon(Icons.arrow_forward),
            texte: 'Continuer',
          ),
        ],
      ],
    );
  }
}

/// Le bus de la dernière fois : un seul appui pour repartir.
class _CarteReprise extends StatelessWidget {
  final Ligne ligne;
  final Bus bus;
  final SensBus sens;
  final VoidCallback onDemarrer;

  const _CarteReprise({
    required this.ligne,
    required this.bus,
    required this.sens,
    required this.onDemarrer,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: ligne.couleur, width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Mon bus', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                _RondLigne(ligne),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ligne ${ligne.numero} · ${bus.immatriculation}',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text('Vers ${ligne.destination(sens)}'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _GrosBouton(
              onPressed: onDemarrer,
              couleur: Colors.green.shade700,
              hauteur: 64,
              icone: const Icon(Icons.play_circle, size: 28),
              texte: 'DÉMARRER LE SERVICE',
            ),
          ],
        ),
      ),
    );
  }
}

/// Message simple quand le serveur ne répond pas.
class _ErreurReseau extends StatelessWidget {
  final VoidCallback onReessayer;
  const _ErreurReseau({required this.onReessayer});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.wifi_off, size: 56),
            const SizedBox(height: 12),
            const Text(
              'Pas de réseau.\nVérifie ta connexion internet.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onReessayer,
              icon: const Icon(Icons.refresh),
              label: const Text('Réessayer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RondLigne extends StatelessWidget {
  final Ligne ligne;
  const _RondLigne(this.ligne);

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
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
              _RondLigne(ligne),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  ligne.nom,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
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
// Écran 3 : le service (GPS + envoi de la position)
// ---------------------------------------------------------------------------

class ServicePage extends StatefulWidget {
  final Session session;
  final Ligne ligne;
  final Bus bus;
  final SensBus sens;

  /// Vrai quand le chauffeur a appuyé sur « Démarrer » depuis l'accueil.
  final bool demarrerTout;

  const ServicePage({
    super.key,
    required this.session,
    required this.ligne,
    required this.bus,
    this.sens = SensBus.aller,
    this.demarrerTout = false,
  });

  @override
  State<ServicePage> createState() => _ServicePageState();
}

class _ServicePageState extends State<ServicePage> {
  late SensBus _sens = widget.sens;
  bool _enService = false;
  bool _envoiEnCours = false;
  Timer? _timer;

  int _envois = 0;
  DateTime? _dernierEnvoi;
  double? _vitesseKmh;
  String? _erreur;
  bool _sessionExpiree = false;

  @override
  void initState() {
    super.initState();
    if (widget.demarrerTout) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _demarrer());
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// Retient la ligne, le bus et le sens pour la prochaine fois.
  void _retenir() {
    memoire.setString(_cleLigne, widget.ligne.id);
    memoire.setString(_cleBus, widget.bus.id);
    memoire.setString(_cleSens, _sens.name);
  }

  Future<bool> _verifierGps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      setState(
        () =>
            _erreur = 'Le GPS est éteint. Allume la localisation du téléphone.',
      );
      return false;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      setState(
        () => _erreur = "L'appli a besoin de ta position. Autorise-la dans les réglages du téléphone.",
      );
      return false;
    }
    return true;
  }

  Future<void> _demarrer() async {
    setState(() => _erreur = null);
    if (!await _verifierGps()) return;
    _retenir();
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
              'vitesse': ?vitesse,
            }),
          )
          .timeout(const Duration(seconds: 5));

      if (!mounted || !_enService) return;
      if (reponse.statusCode >= 200 && reponse.statusCode < 300) {
        setState(() {
          _envois++;
          _dernierEnvoi = DateTime.now();
          _vitesseKmh = vitesse == null ? null : vitesse * 3.6;
          _erreur = null;
        });
      } else if (reponse.statusCode == 401) {
        // Jeton refusé (par exemple après un redémarrage de l'API).
        _timer?.cancel();
        setState(() {
          _enService = false;
          _sessionExpiree = true;
          _erreur = 'Tu as été déconnecté. Reconnecte-toi pour continuer.';
        });
      } else {
        setState(() => _erreur = 'Envoi refusé. Nouvel essai…');
      }
    } on TimeoutException {
      if (mounted) {
        setState(() => _erreur = 'Signal faible. Nouvel essai…');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _erreur = 'Pas de réseau. Nouvel essai…');
      }
    } finally {
      _envoiEnCours = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ligne = widget.ligne;

    final Color couleurStatut;
    final IconData iconeStatut;
    final String texteStatut;
    if (!_enService) {
      couleurStatut = Colors.grey.shade700;
      iconeStatut = Icons.pause_circle;
      texteStatut = 'Service arrêté';
    } else if (_erreur != null) {
      couleurStatut = Colors.orange.shade800;
      iconeStatut = Icons.warning_amber_rounded;
      texteStatut = 'Problème de réseau';
    } else if (_envois == 0) {
      couleurStatut = Colors.orange.shade800;
      iconeStatut = Icons.gps_not_fixed;
      texteStatut = 'Recherche de ta position…';
    } else {
      couleurStatut = Colors.green.shade700;
      iconeStatut = Icons.check_circle;
      texteStatut = 'Tout va bien : les voyageurs voient ton bus';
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
          Text('Je roule vers :', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<SensBus>(
              showSelectedIcon: false,
              segments: [
                for (final sens in SensBus.values)
                  ButtonSegment(
                    value: sens,
                    label: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        ligne.destination(sens),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 15),
                      ),
                    ),
                  ),
              ],
              selected: {_sens},
              onSelectionChanged: (s) {
                setState(() => _sens = s.first);
                if (_enService) _retenir();
              },
            ),
          ),
          const SizedBox(height: 24),
          _GrosBouton(
            hauteur: 76,
            couleur: _enService ? Colors.red.shade700 : Colors.green.shade700,
            onPressed: _enService ? _arreter : _demarrer,
            icone: Icon(
              _enService ? Icons.stop_circle : Icons.play_circle,
              size: 32,
            ),
            texte: _enService ? 'ARRÊTER LE SERVICE' : 'DÉMARRER LE SERVICE',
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
                      Icon(iconeStatut, size: 28, color: couleurStatut),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          texteStatut,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: couleurStatut,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  _Ligne(
                    'Dernier envoi',
                    _dernierEnvoi == null ? '—' : _heure(_dernierEnvoi!),
                  ),
                  _Ligne(
                    'Vitesse',
                    _vitesseKmh == null
                        ? '—'
                        : '${_vitesseKmh!.toStringAsFixed(0)} km/h',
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
              child: Text(
                _erreur!,
                style: TextStyle(
                  color: theme.colorScheme.onErrorContainer,
                  fontSize: 16,
                ),
              ),
            ),
            if (_sessionExpiree) ...[
              const SizedBox(height: 12),
              _GrosBouton(
                onPressed: () => _seDeconnecter(context),
                icone: const Icon(Icons.login),
                texte: 'Me reconnecter',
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
          Text(
            label,
            style: TextStyle(color: Colors.grey.shade700, fontSize: 16),
          ),
          Text(
            valeur,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
