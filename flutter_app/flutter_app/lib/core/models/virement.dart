/// Représente un remboursement suggéré calculé par [regler].
class Virement {
  final String debiteur;
  final String crediteur;
  final int montant;

  const Virement({
    required this.debiteur,
    required this.crediteur,
    required this.montant,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Virement &&
          debiteur == other.debiteur &&
          crediteur == other.crediteur &&
          montant == other.montant;

  @override
  int get hashCode => Object.hash(debiteur, crediteur, montant);

  @override
  String toString() => 'Virement($debiteur -> $crediteur : $montant)';
}
