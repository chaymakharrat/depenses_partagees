import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:depenses_partagees/core/models/depense.dart';
import 'package:depenses_partagees/core/models/groupe.dart';
import 'package:depenses_partagees/core/models/membre.dart';
import 'package:depenses_partagees/core/models/virement.dart';
import 'package:depenses_partagees/core/services/bilan_service.dart';

Depense dep(int id, int montant, String payeur, List<String> benefs, {bool soldee = false}) =>
    Depense(
      id: id,
      date: '2026-11-01',
      montant: montant,
      payeur: Membre(payeur),
      beneficiaires: benefs.map(Membre.new).toList(),
      soldee: soldee,
    );

Groupe groupe(List<String> noms, List<Depense> deps) =>
    Groupe(nom: 'Test', membres: noms.map(Membre.new).toList(), depenses: deps);

int somme(Map<String, int> s) => s.values.fold<int>(0, (a, b) => a + b);

/// Applique les virements aux soldes : tout doit retomber à 0.
Map<String, int> appliquer(Map<String, int> soldes, List<Virement> vs) {
  final r = Map<String, int>.from(soldes);
  for (final v in vs) {
    r[v.debiteur] = r[v.debiteur]! + v.montant;
    r[v.crediteur] = r[v.crediteur]! - v.montant;
  }
  return r;
}

void main() {
  group('BilanService - cas de la colocation', () {
    final g = groupe(['Ali', 'Sara', 'Omar'], [
      dep(1, 90000, 'Ali', ['Ali', 'Sara', 'Omar']),
      dep(2, 60000, 'Sara', ['Ali', 'Sara', 'Omar']),
    ]);

    test('soldes attendus', () {
      expect(BilanService.calculerSoldes(g), {'Ali': 40000, 'Sara': 10000, 'Omar': -50000});
    });

    test('la somme des soldes est nulle', () {
      final s = BilanService.calculerSoldes(g);
      expect(somme(s), 0);
      expect(BilanService.verifierSoldes(s), isTrue);
    });

    test('virements attendus (2 pour 3 membres)', () {
      final v = BilanService.regler(BilanService.calculerSoldes(g));
      expect(
        v,
        unorderedEquals(const [
          Virement(debiteur: 'Omar', crediteur: 'Ali', montant: 40000),
          Virement(debiteur: 'Omar', crediteur: 'Sara', montant: 10000),
        ]),
      );
    });
  });

  group('BilanService - cas particuliers', () {
    test('bénéficiaires partiels + montant indivisible (type « fleures »)', () {
      final g = groupe(['amina', 'salima', 'nouha', 'nedra'], [
        dep(1, 90000, 'amina', ['amina', 'salima', 'nouha', 'nedra']),
        dep(2, 95500, 'salima', ['amina', 'salima', 'nouha', 'nedra']),
        dep(3, 50000, 'nouha', ['amina', 'salima', 'nouha']), // 16666,67 chacun
        dep(4, 120000, 'amina', ['amina', 'salima', 'nouha', 'nedra']),
        dep(5, 80000, 'salima', ['nouha', 'nedra']),
      ]);
      final s = BilanService.calculerSoldes(g);
      final v = BilanService.regler(s);
      expect(somme(s), 0);
      expect(v.length, lessThanOrEqualTo(3));
      expect(appliquer(s, v).values, everyElement(0));
    });

    test('100 millimes entre 3 personnes : la somme reste nulle', () {
      final g = groupe(['A', 'B', 'C'], [dep(1, 100, 'A', ['A', 'B', 'C'])]);
      expect(somme(BilanService.calculerSoldes(g)), 0);
    });

    test('groupe sans dépense : aucun virement', () {
      final g = groupe(['A', 'B'], []);
      final s = BilanService.calculerSoldes(g);
      expect(s.values, everyElement(0));
      expect(BilanService.regler(s), isEmpty);
    });

    test('payeur seul bénéficiaire : aucun solde', () {
      final g = groupe(['A', 'B'], [dep(1, 5000, 'A', ['A'])]);
      expect(BilanService.regler(BilanService.calculerSoldes(g)), isEmpty);
    });

    test('les dépenses soldées sont ignorées', () {
      final g = groupe(['A', 'B'], [dep(1, 5000, 'A', ['A', 'B'], soldee: true)]);
      expect(BilanService.regler(BilanService.calculerSoldes(g)), isEmpty);
    });
  });

  test('propriétés sur 50 groupes aléatoires : somme = 0, ≤ n-1 virements, tout se solde', () {
    final rnd = Random(42);
    for (var t = 0; t < 50; t++) {
      final n = 2 + rnd.nextInt(6);
      final noms = List.generate(n, (i) => 'M$i');
      final deps = List.generate(1 + rnd.nextInt(8), (i) {
        final benefs = noms.where((_) => rnd.nextBool()).toList();
        if (benefs.isEmpty) benefs.add(noms.first);
        return dep(i + 1, 1 + rnd.nextInt(200000), noms[rnd.nextInt(n)], benefs);
      });
      final s = BilanService.calculerSoldes(groupe(noms, deps));
      final v = BilanService.regler(s);

      expect(somme(s), 0, reason: 'essai $t');
      expect(v.length, lessThanOrEqualTo(n - 1), reason: 'essai $t');
      expect(appliquer(s, v).values, everyElement(0), reason: 'essai $t');
    }
  });
}