import 'depense.dart';
import 'membre.dart';

/// Représente un groupe de partage de dépenses.
class Groupe {
  final String nom;
  final List<Membre> membres;
  final List<Depense> depenses;
  final int prochainId;

  Groupe({
    required String nom,
    List<Membre> membres = const [],
    List<Depense> depenses = const [],
    this.prochainId = 1,
  })  : nom = nom.trim(),
        membres = List.unmodifiable(membres),
        depenses = List.unmodifiable(depenses);

  Groupe copyWith({
    String? nom,
    List<Membre>? membres,
    List<Depense>? depenses,
    int? prochainId,
  }) {
    return Groupe(
      nom: nom ?? this.nom,
      membres: membres ?? this.membres,
      depenses: depenses ?? this.depenses,
      prochainId: prochainId ?? this.prochainId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'nom': nom,
      'membres': membres.map((m) => m.nom).toList(),
      'prochain_id': prochainId,
      'depenses': depenses.map((d) => d.toJson()).toList(),
    };
  }

  factory Groupe.fromJson(Map<String, dynamic> json) {
    final nom = (json['nom'] ?? '').toString().trim();
    if (nom.isEmpty) {
      throw const FormatException('Nom de groupe absent ou vide dans le JSON.');
    }

    final rawMembres = json['membres'];
    final membres = rawMembres is List
        ? rawMembres.map((m) => Membre(m.toString())).where((m) => m.nom.isNotEmpty).toList()
        : <Membre>[];

    final rawDepenses = json['depenses'];
    final depenses = rawDepenses is List
        ? rawDepenses
            .whereType<Map>()
            .map((d) => Depense.fromJson(Map<String, dynamic>.from(d)))
            .toList()
        : <Depense>[];

    int prochainId = (json['prochain_id'] as num?)?.toInt() ?? 1;
    if (depenses.isNotEmpty) {
      final maxId = depenses.map((d) => d.id).reduce((a, b) => a > b ? a : b);
      if (prochainId <= maxId) {
        prochainId = maxId + 1;
      }
    }

    return Groupe(
      nom: nom,
      membres: membres,
      depenses: depenses,
      prochainId: prochainId,
    );
  }
}
