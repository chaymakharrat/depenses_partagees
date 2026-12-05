import '../models/groupe.dart';
import '../models/membre.dart';

class NomUtils {
  NomUtils._();

  /// Supprime les espaces en trop : "  Ali   Ben " -> "Ali Ben".
  static String nettoyer(String s) => s.trim().replaceAll(RegExp(r'\s+'), ' ');

  /// Clé de comparaison insensible à la casse.
  static String cle(String s) => nettoyer(s).toLowerCase();

  static bool identiques(String a, String b) => cle(a) == cle(b);

  /// Renvoie l'orthographe existante de [nom] dans [noms] (ou null).
  static String? trouver(Iterable<String> noms, String nom) {
    final k = cle(nom);
    for (final n in noms) {
      if (cle(n) == k) return n;
    }
    return null;
  }

  /// Nettoie un groupe chargé depuis un JSON : fusionne les doublons
  /// « ali » / « Ali » (la première orthographe gagne) dans les membres,
  /// les payeurs et les bénéficiaires.
  static Groupe normaliser(Groupe g) {
    final canon = <String, String>{};
    for (final m in g.membres) {
      final n = nettoyer(m.nom);
      if (n.isNotEmpty) canon.putIfAbsent(cle(n), () => n);
    }
    String c(String n) => canon[cle(n)] ?? nettoyer(n);

    final depenses = g.depenses.map((d) {
      final vus = <String>{};
      final benefs = <Membre>[];
      for (final b in d.beneficiaires) {
        final n = c(b.nom);
        if (vus.add(cle(n))) benefs.add(Membre(n));
      }
      return d.copyWith(payeur: Membre(c(d.payeur.nom)), beneficiaires: benefs);
    }).toList();

    return g.copyWith(
      membres: canon.values.map(Membre.new).toList(),
      depenses: depenses,
    );
  }
}