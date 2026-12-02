import 'dart:convert';

import 'package:depenses_partagees/core/models/groupe.dart';
import 'package:depenses_partagees/core/services/bilan_service.dart';
import 'package:depenses_partagees/core/services/filtre_service.dart';
import 'package:depenses_partagees/core/services/groupe_service.dart';
import 'package:depenses_partagees/core/services/montant_utils.dart';
import 'package:depenses_partagees/core/services/validation_exception.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Validations R1..R5, Montants, Fermetures & JSON', () {
    test('Doublon de membre insensible à la casse refusé (R4)', () {
      var g = GroupeService.creerGroupe('Test Doublon');
      g = GroupeService.ajouterMembre(g, 'ali');
      expect(
        () => GroupeService.ajouterMembre(g, 'Ali'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => GroupeService.ajouterMembre(g, '   '),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Suppression membre refusée si dépense non soldée, autorisée après règlement (R5)', () {
      var g = GroupeService.creerGroupe('Test R5');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterMembre(g, 'Omar');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-04',
        montantInput: 90000,
        payeur: 'Ali',
        beneficiaires: ['Ali', 'Sara'],
      ).groupe;

      expect(
        () => GroupeService.supprimerMembre(g, 'Ali'),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => GroupeService.supprimerMembre(g, 'Sara'),
        throwsA(isA<ValidationException>()),
      );

      // Omar n'est dans aucune dépense
      g = GroupeService.supprimerMembre(g, 'Omar');
      expect(GroupeService.listerMembres(g), ['Ali', 'Sara']);

      // Après règlement des virements, Sara peut être supprimée
      g = GroupeService.marquerSoldees(g).groupe;
      g = GroupeService.supprimerMembre(g, 'Sara');
      expect(GroupeService.listerMembres(g), ['Ali']);
      expect(BilanService.calculerSoldes(g).containsKey('Sara'), isFalse);
    });

    test('Rejet des dates invalides, montants <= 0 et membres inconnus (R1..R3)', () {
      var g = GroupeService.creerGroupe('Validations');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');

      for (final dErr in ['2026-02-30', '01-11-2026', '2026/11/01', 'texte', '']) {
        expect(
          () => GroupeService.ajouterDepense(
            groupe: g,
            date: dErr,
            montantInput: 10000,
            payeur: 'Ali',
          ),
          throwsA(isA<ValidationException>()),
          reason: 'Date invalide non rejetée: $dErr',
        );
      }

      for (final mErr in [0, -1, -50000]) {
        expect(
          () => GroupeService.ajouterDepense(
            groupe: g,
            date: '2026-11-01',
            montantInput: mErr,
            payeur: 'Ali',
          ),
          throwsA(isA<ValidationException>()),
        );
      }

      for (final pErr in ['12.1234', 'abc', '-5', '12.3.4', '', '²', '١٢']) {
        expect(
          () => MontantUtils.parseMontant(pErr),
          throwsA(isA<ValidationException>()),
          reason: 'Montant texte invalide non rejeté: $pErr',
        );
      }

      expect(
        () => GroupeService.ajouterDepense(
          groupe: g,
          date: '2026-11-01',
          montantInput: 10000,
          payeur: 'Inconnu',
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => GroupeService.ajouterDepense(
          groupe: g,
          date: '2026-11-01',
          montantInput: 10000,
          payeur: 'Ali',
          beneficiaires: ['Inconnu'],
        ),
        throwsA(isA<ValidationException>()),
      );
      expect(
        () => GroupeService.ajouterDepense(
          groupe: g,
          date: '2026-11-01',
          montantInput: 10000,
          payeur: 'Ali',
          beneficiaires: [],
        ),
        throwsA(isA<ValidationException>()),
      );
    });

    test('Parsing et formatage des montants', () {
      expect(MontantUtils.parseMontant('12.5'), 12500);
      expect(MontantUtils.parseMontant('12,5'), 12500);
      expect(MontantUtils.parseMontant('12'), 12000);
      expect(MontantUtils.parseMontant('0.001'), 1);
      expect(MontantUtils.parseMontant('100'), 100000);
      expect(MontantUtils.formatMontant(12500), '12,500 TND');
      expect(MontantUtils.formatMontant(0), '0,000 TND');
      expect(MontantUtils.formatMontant(-30000), '-30,000 TND');
      expect(MontantUtils.formatMontant(60000, showPlus: true), '+60,000 TND');
    });

    test('Modification, suppression, tri et fermetures de filtrage (F6..F9)', () {
      var g = GroupeService.creerGroupe('Filtres');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterMembre(g, 'Omar');

      final r1 = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-10-05',
        montantInput: '30',
        payeur: 'Ali',
        beneficiaires: ['Ali', 'Sara'],
        categorie: 'Courses',
        description: 'Légumes',
      );
      g = r1.groupe;
      final r2 = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-10-15',
        montantInput: '50',
        payeur: 'Sara',
        beneficiaires: ['Sara', 'Omar'],
        categorie: 'Transport',
        description: 'Train',
      );
      g = r2.groupe;
      final r3 = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-02',
        montantInput: '40',
        payeur: 'Omar',
        beneficiaires: ['Ali', 'Omar'],
        categorie: 'Courses',
        description: 'Supermarché',
      );
      g = r3.groupe;

      // Fermetures simples et combinées
      expect(
        FiltreService.filtrerDepenses(g.depenses, FiltreService.filtreCategorie('courses'))
            .map((d) => d.id)
            .toList(),
        [r1.depense.id, r3.depense.id],
      );
      expect(
        FiltreService.filtrerDepenses(g.depenses, FiltreService.filtreMembre('ali'))
            .map((d) => d.id)
            .toList(),
        [r1.depense.id, r3.depense.id],
      );
      expect(
        FiltreService.filtrerDepenses(
          g.depenses,
          FiltreService.filtrePeriode(dateDebut: '2026-10-05', dateFin: '2026-10-15'),
        ).map((d) => d.id).toList(),
        [r1.depense.id, r2.depense.id],
      );
      expect(
        FiltreService.filtrerDepenses(
          g.depenses,
          FiltreService.creerFiltre(
            categorie: 'Courses',
            membre: 'Ali',
            dateDebut: '2026-10-01',
            dateFin: '2026-10-31',
          ),
        ).map((d) => d.id).toList(),
        [r1.depense.id],
      );

      // Période inversée rejetée
      expect(
        () => FiltreService.creerFiltre(dateDebut: '2026-11-10', dateFin: '2026-11-01'),
        throwsA(isA<ValidationException>()),
      );

      // Tri par montant et par date
      expect(
        FiltreService.trierDepenses(g.depenses, cle: 'montant', decroissant: true)
            .map((d) => d.id)
            .toList(),
        [r2.depense.id, r3.depense.id, r1.depense.id],
      );
      expect(
        FiltreService.trierDepenses(g.depenses, cle: 'date', decroissant: true)
            .map((d) => d.id)
            .toList(),
        [r3.depense.id, r2.depense.id, r1.depense.id],
      );

      // Modification & suppression
      g = GroupeService.modifierDepense(
        groupe: g,
        depenseId: r1.depense.id,
        montantInput: '45.5',
        description: '',
      ).groupe;
      expect(g.depenses.first.montant, 45500);
      expect(g.depenses.first.description, '');

      g = GroupeService.supprimerDepense(g, r2.depense.id);
      expect(g.depenses.length, 2);
    });

    test('Sérialisation JSON aller-retour compatible groupe.json', () {
      var g = GroupeService.creerGroupe('Test JSON');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-10',
        montantInput: 45000,
        payeur: 'Ali',
        categorie: 'Loyer',
        description: 'Loyer nov.',
      ).groupe;
      g = GroupeService.marquerSoldees(g).groupe;
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-11',
        montantInput: 12500,
        payeur: 'Sara',
        categorie: 'Courses',
        description: 'Pain',
      ).groupe;

      final encoded = jsonEncode(g.toJson());
      final decoded = Groupe.fromJson(jsonDecode(encoded) as Map<String, dynamic>);

      expect(decoded.nom, g.nom);
      expect(decoded.prochainId, g.prochainId);
      expect(decoded.membres.map((m) => m.nom).toList(), ['Ali', 'Sara']);
      expect(decoded.depenses.length, 2);
      expect(decoded.depenses[0].soldee, isTrue);
      expect(decoded.depenses[1].soldee, isFalse);
      expect(decoded.depenses[1].montant, 12500);
    });
  });
}
