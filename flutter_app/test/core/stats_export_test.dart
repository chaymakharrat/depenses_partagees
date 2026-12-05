import 'package:depenses_partagees/core/services/export_service.dart';
import 'package:depenses_partagees/core/services/groupe_service.dart';
import 'package:depenses_partagees/core/services/stats_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('StatsService & ExportService', () {
    test('Statistiques par membre, catégorie (%) et mois', () {
      var g = GroupeService.creerGroupe('Coloc Stats');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-10-10',
        montantInput: 60000,
        payeur: 'Ali',
        categorie: 'courses',
      ).groupe;
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-05',
        montantInput: 40000,
        payeur: 'Sara',
        categorie: 'Transport',
      ).groupe;

      final stats = StatsService.calculer(g);
      expect(stats.totalGeneral, 100000);
      expect(stats.nombreDepenses, 2);

      // Par membre
      expect(stats.parMembre.first.label, 'Ali');
      expect(stats.parMembre.first.montant, 60000);
      expect(stats.parMembre.first.montantSecondaire, 50000);
      expect(stats.parMembre.first.pourcentage, closeTo(60.0, 0.01));

      // Par catégorie
      expect(stats.parCategorie.length, 2);
      expect(stats.parCategorie[0].label, 'Courses');
      expect(stats.parCategorie[0].pourcentage, closeTo(60.0, 0.01));
      expect(stats.parCategorie[1].label, 'Transport');
      expect(stats.parCategorie[1].pourcentage, closeTo(40.0, 0.01));

      // Par mois chronologique
      expect(stats.parMois.map((e) => e.label).toList(), ['2026-10', '2026-11']);
      expect(stats.parMois[0].montant, 60000);
      expect(stats.parMois[1].montant, 40000);
    });

    test('Export TXT et CSV (BOM UTF-8 + séparateur ;)', () {
      var g = GroupeService.creerGroupe('Colocation');
      g = GroupeService.ajouterMembre(g, 'Ali');
      g = GroupeService.ajouterMembre(g, 'Sara');
      g = GroupeService.ajouterMembre(g, 'Omar');
      g = GroupeService.ajouterDepense(
        groupe: g,
        date: '2026-11-01',
        montantInput: 90000,
        payeur: 'Ali',
      ).groupe;

      final txt = ExportService.genererBilanTexte(g);
      expect(txt, contains('BILAN DE RÈGLEMENT — COLOCATION'));
      expect(txt, contains('60,000 TND'));
      expect(txt, contains('Sara → Ali'));
      expect(txt, contains('Omar → Ali'));

      final csv = ExportService.genererBilanCsv(g);
      expect(csv.startsWith('\uFEFFSection;Membre / Débiteur;'), isTrue);
      expect(csv, contains('Solde;Ali;;60000;60,000 TND'));
      expect(csv, contains('Virement;Sara;Ali;30000;30,000 TND'));
    });
  });
}
