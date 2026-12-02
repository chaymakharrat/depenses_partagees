import 'dart:math';

import 'package:depenses_partagees/core/models/virement.dart';
import 'package:depenses_partagees/core/services/bilan_service.dart';
import 'package:depenses_partagees/core/services/groupe_service.dart';
import 'package:depenses_partagees/core/services/repartition_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BilanService & Répartition', () {
    test("Exemple de l'énoncé : Ali 90 TND pour Ali, Sara, Omar", () {
      var g = GroupeService.creerGroupe('Coloc Test');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterMembre(g, 'Omar');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-01',
        montantInput: 90000,
        payeur: 'Ali',
        beneficiaires: ['Ali', 'Sara', 'Omar'],
        categorie: 'Courses',
      ).groupe;

      final s = BilanService.calculerSoldes(g);
      expect(BilanService.soldePourMembre(s, 'Ali'), 60000);
      expect(BilanService.soldePourMembre(s, 'Sara'), -30000);
      expect(BilanService.soldePourMembre(s, 'Omar'), -30000);
      expect(BilanService.verifierSoldes(s), isTrue);

      final virements = BilanService.regler(s);
      expect(virements.length, 2);
      expect(
        virements.toSet(),
        {
          const Virement(debiteur: 'Sara', crediteur: 'Ali', montant: 30000),
          const Virement(debiteur: 'Omar', crediteur: 'Ali', montant: 30000),
        },
      );
    });

    test("Groupe d'un seul membre : solde 0, aucun virement", () {
      var g = GroupeService.creerGroupe('Solo');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-02',
        montantInput: 50000,
        payeur: 'Ali',
        beneficiaires: ['Ali'],
      ).groupe;

      final s = BilanService.calculerSoldes(g);
      expect(s['Ali'], 0);
      expect(BilanService.verifierSoldes(s), isTrue);
      expect(BilanService.regler(s), isEmpty);
    });

    test('Répartition 100 TND entre 3 : +1 millime à Ali (ordre alphabétique)', () {
      var g = GroupeService.creerGroupe('Trio');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Omar');

      final parts = repartirDepense(100000, g.membres);
      expect(parts['Ali'], 33334);
      expect(parts['Omar'], 33333);
      expect(parts['Sara'], 33333);
      expect(parts.values.fold<int>(0, (a, b) => a + b), 100000);

      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-03',
        montantInput: 100000,
        payeur: 'Ali',
      ).groupe; // beneficiaires == null => tous par défaut

      final s = BilanService.calculerSoldes(g);
      expect(s['Ali'], 66666);
      expect(s['Omar'], -33333);
      expect(s['Sara'], -33333);
      expect(s.values.fold<int>(0, (a, b) => a + b), 0);
      expect(BilanService.verifierSoldes(s), isTrue);
    });

    test('Dépenses croisées et règlement minimal', () {
      var g = GroupeService.creerGroupe('Croisé');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterMembre(g, 'Omar');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-01',
        montantInput: 90000,
        payeur: 'Ali',
      ).groupe;
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-02',
        montantInput: 60000,
        payeur: 'Sara',
      ).groupe;

      final s = BilanService.calculerSoldes(g);
      expect(s['Ali'], 40000);
      expect(s['Sara'], 10000);
      expect(s['Omar'], -50000);
      expect(BilanService.verifierSoldes(s), isTrue);

      final v = BilanService.regler(s);
      expect(v.length, 2);
      expect(
        v.toSet(),
        {
          const Virement(debiteur: 'Omar', crediteur: 'Ali', montant: 40000),
          const Virement(debiteur: 'Omar', crediteur: 'Sara', montant: 10000),
        },
      );
    });

    test('verifierSoldes respecte la tolérance de 10 millimes (0,01 TND)', () {
      expect(BilanService.verifierSoldes({'Ali': 5, 'Sara': -5}), isTrue);
      expect(BilanService.verifierSoldes({'Ali': 10, 'Sara': 0}), isTrue);
      expect(BilanService.verifierSoldes({'Ali': 11, 'Sara': 0}), isFalse);
      expect(BilanService.verifierSoldes({'Ali': -11, 'Sara': 0}), isFalse);
      expect(BilanService.verifierSoldes({'Ali': 0, 'Sara': 0}), isTrue);
    });

    test('marquerSoldees remet les soldes actifs à 0 et conserve historique', () {
      var g = GroupeService.creerGroupe('Clôture');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterMembre(g, 'Omar');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-01',
        montantInput: 90000,
        payeur: 'Ali',
      ).groupe;

      final r1 = GroupeService.marquerSoldees(g);
      expect(r1.nbMarquees, 1);
      g = r1.groupe;

      final r2 = GroupeService.marquerSoldees(g);
      expect(r2.nbMarquees, 0);

      final soldes = BilanService.calculerSoldes(g);
      expect(soldes.values.every((v) => v == 0), isTrue);
      expect(BilanService.regler(soldes), isEmpty);
      expect(
        BilanService.calculerSoldes(g, inclureSoldees: true)['Ali'],
        60000,
      );
    });

    test('Test aléatoire (200 groupes) : somme nulle, <= n-1 virements, solde final 0', () {
      final rng = Random(42);
      for (var iter = 0; iter < 200; iter++) {
        final n = 1 + rng.nextInt(8);
        var g = GroupeService.creerGroupe('Rand_$iter');
        for (var i = 0; i < n; i++) {
          g = GroupeService.ajouterMembre(g, 'M$i');
        }
        final nbDeps = 1 + rng.nextInt(10);
        for (var d = 0; d < nbDeps; d++) {
          final payeur = g.membres[rng.nextInt(n)].nom;
          final benefs = g.membres
              .where((_) => rng.nextBool())
              .map((m) => m.nom)
              .toList();
          if (benefs.isEmpty) {
            benefs.add(g.membres[rng.nextInt(n)].nom);
          }
          g = GroupeService.ajouterDepense(
            groupe: g,
            date: '2026-11-10',
            montantInput: 1 + rng.nextInt(500000),
            payeur: payeur,
            beneficiaires: benefs,
          ).groupe;
        }

        final soldes = BilanService.calculerSoldes(g);
        expect(soldes.values.fold<int>(0, (a, b) => a + b), 0);
        expect(BilanService.verifierSoldes(soldes), isTrue);

        final virements = BilanService.regler(soldes);
        expect(virements.length, lessThanOrEqualTo(max(0, n - 1)));

        final apres = Map<String, int>.from(soldes);
        for (final v in virements) {
          apres[v.debiteur] = apres[v.debiteur]! + v.montant;
          apres[v.crediteur] = apres[v.crediteur]! - v.montant;
        }
        expect(apres.values.every((v) => v == 0), isTrue);
      }
    });
  });
}
