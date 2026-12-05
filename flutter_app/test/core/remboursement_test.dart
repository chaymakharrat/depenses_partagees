import 'package:flutter_test/flutter_test.dart';
import 'package:depenses_partagees/core/models/depense.dart';
import 'package:depenses_partagees/core/models/groupe.dart';
import 'package:depenses_partagees/core/models/membre.dart';
import 'package:depenses_partagees/core/models/remboursement.dart';
import 'package:depenses_partagees/core/services/bilan_service.dart';
import 'package:depenses_partagees/core/services/nom_utils.dart';
import 'package:depenses_partagees/core/services/remboursement_service.dart';

Depense dep(int id, int montant, String payeur, List<String> benefs) => Depense(
      id: id,
      date: '2026-11-01',
      montant: montant,
      payeur: Membre(payeur),
      beneficiaires: benefs.map(Membre.new).toList(),
    );

void main() {
  final g = Groupe(
    nom: 'Colocation',
    membres: ['Ali', 'Sara', 'Omar'].map(Membre.new).toList(),
    depenses: [
      dep(1, 90000, 'Ali', ['Ali', 'Sara', 'Omar']),
      dep(2, 60000, 'Sara', ['Ali', 'Sara', 'Omar']),
    ],
  );

  group('Remboursements', () {
    test('un remboursement partiel met à jour les soldes', () {
      const r = Remboursement(id: 1, date: '2026-11-22', montant: 30000, de: 'Omar', a: 'Ali');
      final s = RemboursementService.soldesNets(g, [r]);
      expect(s, {'Ali': 10000, 'Sara': 10000, 'Omar': -20000});
      expect(s.values.fold<int>(0, (a, b) => a + b), 0);
    });

    test('un remboursement complet réduit le plan à 1 virement', () {
      const r = Remboursement(id: 1, date: '2026-11-22', montant: 40000, de: 'Omar', a: 'Ali');
      final v = BilanService.regler(RemboursementService.soldesNets(g, [r]));
      expect(v.length, 1);
      expect(v.first.debiteur, 'Omar');
      expect(v.first.crediteur, 'Sara');
      expect(v.first.montant, 10000);
    });

    test('les remboursements archivés sont ignorés', () {
      const r = Remboursement(
          id: 1, date: '2026-11-22', montant: 40000, de: 'Omar', a: 'Ali', archive: true);
      expect(RemboursementService.soldesNets(g, [r]), BilanService.calculerSoldes(g));
    });

    test('refus : montant supérieur à la dette', () {
      final r = RemboursementService.creer(
          groupe: g, existants: const [], de: 'Omar', a: 'Ali', montant: '60', date: '2026-11-22');
      expect(r.erreur, isNotNull);
      expect(r.remboursement, isNull);
    });

    test('refus : même personne, montant invalide, personne qui ne doit rien', () {
      String? e(String de, String a, String m) => RemboursementService.creer(
              groupe: g, existants: const [], de: de, a: a, montant: m, date: '2026-11-22')
          .erreur;
      expect(e('Ali', 'ali', '10'), isNotNull);
      expect(e('Omar', 'Ali', 'abc'), isNotNull);
      expect(e('Omar', 'Ali', '0'), isNotNull);
      expect(e('Ali', 'Omar', '10'), isNotNull); // Ali n'a pas de dette
    });

    test('acceptation avec noms insensibles à la casse', () {
      final r = RemboursementService.creer(
          groupe: g, existants: const [], de: 'omar', a: 'ALI', montant: '30,5', date: '2026-11-22');
      expect(r.erreur, isNull);
      expect(r.remboursement!.de, 'Omar');
      expect(r.remboursement!.montant, 30500);
    });

    test('parserMontant / formaterSaisie', () {
      expect(RemboursementService.parserMontant('30'), 30000);
      expect(RemboursementService.parserMontant('12,5'), 12500);
      expect(RemboursementService.parserMontant('0.001'), 1);
      expect(RemboursementService.parserMontant('1.2345'), isNull);
      expect(RemboursementService.parserMontant('-5'), isNull);
      expect(RemboursementService.formaterSaisie(40000), '40');
      expect(RemboursementService.formaterSaisie(40500), '40.5');
    });
  });

  group('Casse des noms', () {
    test('trouver ignore la casse et les espaces', () {
      expect(NomUtils.trouver(['Ali', 'Sara'], '  ali '), 'Ali');
      expect(NomUtils.trouver(['Ali'], 'Omar'), isNull);
    });

    test('normaliser fusionne « ali » et « Ali » partout', () {
      final sale = Groupe(
        nom: 'X',
        membres: ['Ali', 'ali', 'Sara'].map(Membre.new).toList(),
        depenses: [dep(1, 3000, 'ali', ['ALI', 'Ali', 'sara'])],
      );
      final propre = NomUtils.normaliser(sale);
      expect(propre.membres.map((m) => m.nom), ['Ali', 'Sara']);
      expect(propre.depenses.first.payeur.nom, 'Ali');
      expect(propre.depenses.first.beneficiaires.map((b) => b.nom), ['Ali', 'Sara']);
      expect(BilanService.calculerSoldes(propre).keys, unorderedEquals(['Ali', 'Sara']));
    });
  });
}