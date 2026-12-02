import '../models/groupe.dart';
import 'bilan_service.dart';
import 'montant_utils.dart';

/// Génération du bilan de règlement aux formats TXT et CSV (F14).
class ExportService {
  ExportService._();

  /// Génère la synthèse textuelle complète des soldes et des virements suggérés.
  static String genererBilanTexte(Groupe groupe) {
    final soldes = BilanService.calculerSoldes(groupe);
    final equilibre = BilanService.verifierSoldes(soldes);
    final virements = BilanService.regler(soldes);
    final nbNonSoldees = groupe.depenses.where((d) => !d.soldee).length;

    final lignes = <String>[
      '==============================================================',
      '  BILAN DE RÈGLEMENT — ${groupe.nom.toUpperCase()}',
      '==============================================================',
      '  Dépenses non soldées prises en compte : $nbNonSoldees sur ${groupe.depenses.length}',
      '',
      '  ── SOLDES INDIVIDUELS ──────────────────────────────────────',
    ];

    final nomsTries = soldes.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    if (nomsTries.isEmpty) {
      lignes.add('  Aucun membre enregistré.');
    } else {
      for (final nom in nomsTries) {
        final solde = soldes[nom]!;
        final statut = solde > 0
            ? 'Créditeur +'
            : (solde < 0 ? 'Débiteur  -' : 'Équilibré =');
        final montantStr =
            MontantUtils.formatMontant(solde).padLeft(13);
        lignes.add('  ${nom.padRight(15)} $montantStr   $statut');
      }
    }

    final somme = soldes.values.fold<int>(0, (acc, v) => acc + v);
    lignes.add(
      '\n  Somme de contrôle : ${MontantUtils.formatMontant(somme)}  '
      '${equilibre ? "✔ Équilibrée" : "✖ DÉSÉQUILIBRÉE"}',
    );

    lignes.add('\n  ── PLAN DE RÈGLEMENT (VIREMENTS SUGGÉRÉS) ───────────────');
    if (virements.isEmpty) {
      lignes.add(
        "  Aucun virement nécessaire (tous les membres sont à l'équilibre).",
      );
    } else {
      for (var i = 0; i < virements.length; i++) {
        final v = virements[i];
        lignes.add(
          '  ${i + 1}. ${v.debiteur} → ${v.crediteur}  :  ${MontantUtils.formatMontant(v.montant)}',
        );
      }
      final maxV = groupe.membres.length > 1 ? groupe.membres.length - 1 : 0;
      lignes.add('\n  Nombre de virements : ${virements.length} (≤ $maxV)');
    }

    lignes.add('==============================================================');
    return lignes.join('\n');
  }

  /// Génère le bilan au format CSV avec BOM UTF-8 (`\uFEFF`) et séparateur `;`
  /// pour une ouverture sans erreur d'accents ni de colonnes sous Excel.
  static String genererBilanCsv(Groupe groupe) {
    final soldes = BilanService.calculerSoldes(groupe);
    final virements = BilanService.regler(soldes);

    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(
      'Section;Membre / Débiteur;Créditeur;Montant (millimes);Montant formaté',
    );

    final nomsTries = soldes.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

    for (final nom in nomsTries) {
      final solde = soldes[nom]!;
      buffer.writeln(
        [
          'Solde',
          _csvCell(nom),
          '',
          solde.toString(),
          _csvCell(MontantUtils.formatMontant(solde)),
        ].join(';'),
      );
    }

    for (final v in virements) {
      buffer.writeln(
        [
          'Virement',
          _csvCell(v.debiteur),
          _csvCell(v.crediteur),
          v.montant.toString(),
          _csvCell(MontantUtils.formatMontant(v.montant)),
        ].join(';'),
      );
    }

    return buffer.toString();
  }

  static String _csvCell(String value) {
    final needsQuotes =
        value.contains(';') || value.contains('"') || value.contains('\n');
    if (!needsQuotes) return value;
    return '"${value.replaceAll('"', '""')}"';
  }
}
