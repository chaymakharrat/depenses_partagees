/// Un remboursement réel : « [de] a remboursé [a] ». Montant en millimes.
class Remboursement {
  final int id;
  final String date; // yyyy-MM-dd
  final int montant;
  final String de;
  final String a;
  final String note;

  /// Archivé quand on clique sur « Marquer tout comme soldé » :
  /// il reste dans l'historique mais n'entre plus dans le calcul des soldes.
  final bool archive;

  const Remboursement({
    required this.id,
    required this.date,
    required this.montant,
    required this.de,
    required this.a,
    this.note = '',
    this.archive = false,
  });

  Remboursement copyWith({bool? archive}) => Remboursement(
        id: id,
        date: date,
        montant: montant,
        de: de,
        a: a,
        note: note,
        archive: archive ?? this.archive,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'date': date,
        'montant': montant,
        'de': de,
        'a': a,
        'note': note,
        'archive': archive,
      };

  factory Remboursement.fromJson(Map<String, dynamic> j) => Remboursement(
        id: (j['id'] as num).toInt(),
        date: j['date'].toString(),
        montant: (j['montant'] as num).toInt(),
        de: j['de'].toString(),
        a: j['a'].toString(),
        note: j['note']?.toString() ?? '',
        archive: j['archive'] == true,
      );
}