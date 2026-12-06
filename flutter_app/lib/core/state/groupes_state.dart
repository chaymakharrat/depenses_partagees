import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/groupe.dart';
import '../services/nom_utils.dart';
import 'app_state.dart';

/// Liste de tous les groupes. Chaque groupe est un [AppState].
class GroupesState extends ChangeNotifier {
  static const _cle = 'groupes_v2';
  static const _cleAmorce = 'groupes_amorce_v2';
  static const _assets = [
    'assets/data/colocation.json',
    'assets/data/fleures.json',
    'assets/data/tayara.json',
  ];

  final List<AppState> _items = [];
  SharedPreferences? _prefs;

  /// Du plus récemment modifié au plus ancien.
  List<AppState> get groupes {
    final l = [..._items];
    l.sort((a, b) => b.maj.compareTo(a.maj));
    return l;
  }

  static Future<GroupesState> charger() async {
    final s = GroupesState();
    try {
      s._prefs = await SharedPreferences.getInstance();
    } catch (_) {}
    final raw = s._prefs?.getString(_cle);
    if (raw != null) {
      try {
        for (final e in jsonDecode(raw) as List) {
          s._attacher(AppState.fromJson(Map<String, dynamic>.from(e as Map)));
        }
      } catch (_) {}
    } else if (s._prefs?.getBool(_cleAmorce) != true) {
      await s._amorcer(); // premier lancement : on lit les JSON des assets
    }
    return s;
  }

  Future<void> _amorcer() async {
    for (var i = 0; i < _assets.length; i++) {
      try {
        final raw = await rootBundle.loadString(_assets[i]);
        final g = NomUtils.normaliser(
          Groupe.fromJson(jsonDecode(raw) as Map<String, dynamic>),
        );
        _attacher(
          AppState(
            id: _nouvelId(),
            groupe: g,
            maj: DateTime.now().subtract(Duration(minutes: i)),
          ),
        );
      } catch (_) {}
    }
    await _prefs?.setBool(_cleAmorce, true);
    await _sauver();
  }

  String _nouvelId() =>
      'g${DateTime.now().microsecondsSinceEpoch}_${_items.length}';

  void _attacher(AppState s) {
    s.validerNomGroupe = (nom) => valideNom(nom, sauf: s.id);
    s.addListener(_surChangement);
    _items.add(s);
  }

  void _surChangement() {
    _sauver();
    notifyListeners();
  }

  Future<void> _sauver() async {
    try {
      await _prefs?.setString(
        _cle,
        jsonEncode(_items.map((s) => s.toJson()).toList()),
      );
    } catch (_) {}
  }

  /// Nom vide ou déjà pris (sans tenir compte de la casse) -> message d'erreur.
  String? valideNom(String nom, {String? sauf}) {
    final n = NomUtils.nettoyer(nom);
    if (n.isEmpty) return 'Le nom du groupe ne peut pas être vide.';
    final pris = _items.any(
      (g) => g.id != sauf && NomUtils.identiques(g.groupe.nom, n),
    );
    return pris ? 'Un groupe « $n » existe déjà.' : null;
  }

  ({AppState? groupe, String? erreur}) creer(String nom) {
    final err = valideNom(nom);
    if (err != null) return (groupe: null, erreur: err);
    final s = AppState(
      id: _nouvelId(),
      groupe: Groupe(nom: NomUtils.nettoyer(nom)),
    );
    _attacher(s);
    _surChangement();
    return (groupe: s, erreur: null);
  }

  void supprimer(String id) {
    final i = _items.indexWhere((s) => s.id == id);
    if (i < 0) return;
    _items[i].removeListener(_surChangement);
    _items.removeAt(i);
    _surChangement();
  }
}
