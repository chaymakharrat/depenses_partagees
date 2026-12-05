import 'package:flutter/foundation.dart';
import '../models/groupe.dart';
import '../models/remboursement.dart';
import '../services/groupe_service.dart';
import '../services/nom_utils.dart';
import '../services/remboursement_service.dart';
import '../services/validation_exception.dart';

/// État d'UN groupe (+ ses remboursements). La sauvegarde est faite par
/// [GroupesState], qui écoute ce notifier.
/// Chaque méthode renvoie `null` si OK, sinon un message d'erreur à afficher.
class AppState extends ChangeNotifier {
  final String id;
  Groupe groupe;
  List<Remboursement> remboursements;
  DateTime maj;

  /// Branché par GroupesState : refuse un nom de groupe vide ou déjà pris.
  String? Function(String nom)? validerNomGroupe;

  AppState({
    required this.id,
    required this.groupe,
    List<Remboursement> remboursements = const [],
    DateTime? maj,
  })  : remboursements = List.unmodifiable(remboursements),
        maj = maj ?? DateTime.now();

  factory AppState.fromJson(Map<String, dynamic> json) {
    final g = NomUtils.normaliser(
        Groupe.fromJson(Map<String, dynamic>.from(json['groupe'] as Map)));
    final raw = json['remboursements'];
    final rs = raw is List
        ? raw
            .whereType<Map>()
            .map((r) => Remboursement.fromJson(Map<String, dynamic>.from(r)))
            .toList()
        : <Remboursement>[];
    return AppState(
      id: json['id'].toString(),
      groupe: g,
      remboursements: rs,
      maj: DateTime.tryParse(json['maj']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'maj': maj.toIso8601String(),
        'groupe': groupe.toJson(),
        'remboursements': remboursements.map((r) => r.toJson()).toList(),
      };

  /// Soldes après prise en compte des remboursements.
  Map<String, int> get soldes => RemboursementService.soldesNets(groupe, remboursements);

  void _touch() {
    maj = DateTime.now();
    notifyListeners();
  }

  String? _maj(Groupe Function() action) {
    try {
      groupe = action();
    } on ValidationException catch (e) {
      return e.message;
    } catch (e) {
      return 'Erreur : $e';
    }
    _touch();
    return null;
  }

  String? renommer(String nom) {
    final err = validerNomGroupe?.call(nom);
    if (err != null) return err;
    return _maj(() => GroupeService.renommerGroupe(groupe, NomUtils.nettoyer(nom)));
  }

  String? ajouterMembre(String nom) {
    final propre = NomUtils.nettoyer(nom);
    if (propre.isEmpty) return 'Le prénom ne peut pas être vide.';
    final existant = NomUtils.trouver(groupe.membres.map((m) => m.nom), propre);
    if (existant != null) {
      return '« $existant » est déjà dans le groupe (la casse ne compte pas).';
    }
    return _maj(() => GroupeService.ajouterMembre(groupe, propre));
  }

  String? supprimerMembre(String nom) {
    final utilise = remboursements
        .any((r) => NomUtils.identiques(r.de, nom) || NomUtils.identiques(r.a, nom));
    if (utilise) {
      return '$nom apparaît dans des remboursements : supprimez-les d\'abord.';
    }
    return _maj(() => GroupeService.supprimerMembre(groupe, nom));
  }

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

  // ---- Remboursements ----

  String? ajouterRemboursement({
    required String de,
    required String a,
    required String montant,
    required String date,
    String note = '',
  }) {
    final r = RemboursementService.creer(
      groupe: groupe,
      existants: remboursements,
      de: de,
      a: a,
      montant: montant,
      date: date,
      note: note,
    );
    if (r.erreur != null) return r.erreur;
    remboursements = [...remboursements, r.remboursement!];
    _touch();
    return null;
  }

  String? supprimerRemboursement(int id) {
    if (!remboursements.any((r) => r.id == id)) return 'Remboursement introuvable.';
    remboursements = remboursements.where((r) => r.id != id).toList();
    _touch();
    return null;
  }

  /// Solde tout : les dépenses sont marquées soldées ET les remboursements
  /// archivés (sinon ils fausseraient les soldes d'un groupe déjà clos).
  int marquerSoldees() {
    final r = GroupeService.marquerSoldees(groupe);
    groupe = r.groupe;
    remboursements = remboursements.map((x) => x.copyWith(archive: true)).toList();
    _touch();
    return r.nbMarquees;
  }

  /// Vide le groupe (membres, dépenses, remboursements) mais garde son nom.
  void vider() {
    groupe = Groupe(nom: groupe.nom);
    remboursements = const [];
    _touch();
  }
}