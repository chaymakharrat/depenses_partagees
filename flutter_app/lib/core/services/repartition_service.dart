import '../models/membre.dart';
import 'validation_exception.dart';

/// Répartit équitablement un montant en millimes entre bénéficiaires.
///
/// Règle d'arrondi documentée (identique à noyau.py) :
///   - Chaque bénéficiaire reçoit `base = montant ~/ n`.
///   - Le reste `r = montant % n` est attribué à raison de `+1` millime aux
///     `r` premiers bénéficiaires dans l'ordre alphabétique insensible à la casse.
///   - La somme des parts est toujours exactement égale à `montant`.
Map<String, int> repartirDepense(int montant, List<Membre> beneficiaires) {
  if (beneficiaires.isEmpty) {
    throw const ValidationException('La liste des bénéficiaires est vide.');
  }

  // Déduplication insensible à la casse par sécurité
  final Map<String, String> uniques = {};
  for (final b in beneficiaires) {
    uniques.putIfAbsent(b.nom.toLowerCase(), () => b.nom);
  }

  final nomsTries = uniques.values.toList()
    ..sort((a, b) {
      final cmp = a.toLowerCase().compareTo(b.toLowerCase());
      return cmp != 0 ? cmp : a.compareTo(b);
    });

  final n = nomsTries.length;
  final base = montant ~/ n;
  final reste = montant % n;

  final Map<String, int> repartition = {};
  for (var i = 0; i < n; i++) {
    repartition[nomsTries[i]] = base + (i < reste ? 1 : 0);
  }

  assert(
    repartition.values.fold<int>(0, (a, b) => a + b) == montant,
    'Invariant violé : la somme des parts doit valoir montant.',
  );
  return repartition;
}
