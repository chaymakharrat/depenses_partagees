import 'membre.dart';

/// Représente une dépense partagée au sein d'un groupe.
///
/// Le montant est stocké en millimes (entier : 1 TND = 1 000 millimes).
class Depense {
  final int id;
  final String date;
  final int montant;
  final Membre payeur;
  final List<Membre> beneficiaires;
  final String categorie;
  final String description;
  final bool soldee;

  Depense({
    required this.id,
    required this.date,
    required this.montant,
    required this.payeur,
    required List<Membre> beneficiaires,
    String categorie = 'Général',
    String description = '',
    this.soldee = false,
  })  : beneficiaires = List.unmodifiable(beneficiaires),
        categorie = categorie.trim().isEmpty ? 'Général' : categorie.trim(),
        description = description.trim();

  Depense copyWith({
    int? id,
    String? date,
    int? montant,
    Membre? payeur,
    List<Membre>? beneficiaires,
    String? categorie,
    String? description,
    bool? soldee,
  }) {
    return Depense(
      id: id ?? this.id,
      date: date ?? this.date,
      montant: montant ?? this.montant,
      payeur: payeur ?? this.payeur,
      beneficiaires: beneficiaires ?? this.beneficiaires,
      categorie: categorie ?? this.categorie,
      description: description ?? this.description,
      soldee: soldee ?? this.soldee,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'date': date,
      'montant': montant,
      'payeur': payeur.nom,
      'beneficiaires': beneficiaires.map((b) => b.nom).toList(),
      'categorie': categorie,
      'description': description,
      'soldee': soldee,
    };
  }

  factory Depense.fromJson(Map<String, dynamic> json) {
    final rawBenefs = json['beneficiaires'];
    final benefList = rawBenefs is List
        ? rawBenefs.map((e) => Membre(e.toString())).toList()
        : <Membre>[];
    final rawMontant = json['montant'];
    final int montantInt = rawMontant is int
        ? rawMontant
        : (rawMontant is num ? rawMontant.round() : int.parse(rawMontant.toString()));

    return Depense(
      id: (json['id'] as num).toInt(),
      date: json['date'].toString(),
      montant: montantInt,
      payeur: Membre(json['payeur'].toString()),
      beneficiaires: benefList,
      categorie: json['categorie']?.toString() ?? 'Général',
      description: json['description']?.toString() ?? '',
      soldee: json['soldee'] == true,
    );
  }
}
