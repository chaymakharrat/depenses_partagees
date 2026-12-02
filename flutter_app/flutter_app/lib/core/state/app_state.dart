import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/groupe.dart';
import '../services/date_utils.dart';
import '../services/groupe_service.dart';
import '../services/validation_exception.dart';

/// État global de l'application : un groupe + sauvegarde locale.
/// Chaque méthode renvoie `null` si OK, sinon un message d'erreur à afficher.
class AppState extends ChangeNotifier {
  static const _cle = 'groupe_v1';
  Groupe groupe = Groupe(nom: 'Mon groupe');
  SharedPreferences? _prefs;

  static Future<AppState> charger() async {
    final s = AppState();
    try {
      s._prefs = await SharedPreferences.getInstance();
      final raw = s._prefs!.getString(_cle);
      if (raw != null) {
        s.groupe = Groupe.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        return s;
      }
    } catch (_) {}
    s.groupe = _construireDemo();
    s._sauver();
    return s;
  }

  static Groupe _construireDemo() {
    var g = GroupeService.creerGroupe('Voyage Djerba');
    for (final n in ['Ali', 'Sara', 'Omar']) {
      g = GroupeService.ajouterMembre(g, n);
    }
    String jour(int ilYa) =>
        AppDateUtils.toIso(DateTime.now().subtract(Duration(days: ilYa)));
    Groupe dep(Groupe g, int ilYa, int montant, String payeur, String cat,
        String desc, [List<String>? benefs]) {
      return GroupeService.ajouterDepense(
        groupe: g,
        date: jour(ilYa),
        montantInput: montant,
        payeur: payeur,
        beneficiaires: benefs,
        categorie: cat,
        description: desc,
      ).groupe;
    }

    g = dep(g, 6, 90000, 'Ali', 'Courses', 'Courses du marché');
    g = dep(g, 4, 54000, 'Sara', 'Restaurant', 'Dîner à la plage');
    g = dep(g, 3, 36000, 'Omar', 'Transport', 'Location de voiture');
    g = dep(g, 2, 120000, 'Ali', 'Logement', 'Maison de vacances');
    g = dep(g, 1, 24000, 'Sara', 'Loisirs', 'Jet ski', ['Sara', 'Omar']);
    return g;
  }

  Future<void> _sauver() async {
    try {
      await _prefs?.setString(_cle, jsonEncode(groupe.toJson()));
    } catch (_) {}
  }

  String? _maj(Groupe Function() action) {
    try {
      groupe = action();
    } on ValidationException catch (e) {
      return e.message;
    } catch (e) {
      return 'Erreur : $e';
    }
    _sauver();
    notifyListeners();
    return null;
  }

  String? renommer(String nom) => _maj(() => GroupeService.renommerGroupe(groupe, nom));
  String? ajouterMembre(String nom) => _maj(() => GroupeService.ajouterMembre(groupe, nom));
  String? supprimerMembre(String nom) => _maj(() => GroupeService.supprimerMembre(groupe, nom));
  String? supprimerDepense(int id) => _maj(() => GroupeService.supprimerDepense(groupe, id));

  String? ajouterDepense({
    required String date,
    required String montant,
    required String payeur,
    required List<String> beneficiaires,
    required String categorie,
    required String description,
  }) =>
      _maj(() => GroupeService.ajouterDepense(
            groupe: groupe,
            date: date,
            montantInput: montant,
            payeur: payeur,
            beneficiaires: beneficiaires,
            categorie: categorie,
            description: description,
          ).groupe);

  String? modifierDepense(
    int id, {
    required String date,
    required String montant,
    required String payeur,
    required List<String> beneficiaires,
    required String categorie,
    required String description,
    required bool soldee,
  }) =>
      _maj(() => GroupeService.modifierDepense(
            groupe: groupe,
            depenseId: id,
            date: date,
            montantInput: montant,
            payeur: payeur,
            beneficiaires: beneficiaires,
            categorie: categorie,
            description: description,
            soldee: soldee,
          ).groupe);

  int marquerSoldees() {
    final r = GroupeService.marquerSoldees(groupe);
    groupe = r.groupe;
    _sauver();
    notifyListeners();
    return r.nbMarquees;
  }

  void chargerDemo() {
    groupe = _construireDemo();
    _sauver();
    notifyListeners();
  }

  void vider() {
    groupe = Groupe(nom: 'Mon groupe');
    _sauver();
    notifyListeners();
  }
}
