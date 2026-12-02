/// Représente un membre d'un groupe de dépenses partagées.
///
/// L'égalité et le hachage sont insensibles à la casse ('ali' == 'Ali').
class Membre {
  final String nom;

  Membre(String nom) : nom = nom.trim();

  @override
  String toString() => nom;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Membre && nom.toLowerCase() == other.nom.toLowerCase();

  @override
  int get hashCode => nom.toLowerCase().hashCode;
}
