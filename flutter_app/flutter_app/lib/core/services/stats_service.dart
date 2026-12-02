import '../constants/app_categories.dart';
import '../models/groupe.dart';
import 'groupe_service.dart';
import 'repartition_service.dart';

/// Élément statistique agrégé pour les graphiques en barres (F13).
class StatEntry {
  final String label;
  final int montant;
  final double pourcentage;
  final int? montantSecondaire;

  const StatEntry({
    required this.label,
    required this.montant,
    required this.pourcentage,
    this.montantSecondaire,
  });
}

/// Synthèse statistique complète d'un groupe (F13).
class StatsGroupe {
  final int totalGeneral;
  final int nombreDepenses;
  final int nombreNonSoldees;
  final List<StatEntry> parMembre;
  final List<StatEntry> parCategorie;
  final List<StatEntry> parMois;

  const StatsGroupe({
    required this.totalGeneral,
    required this.nombreDepenses,
    required this.nombreNonSoldees,
    required this.parMembre,
    required this.parCategorie,
    required this.parMois,
  });
}

/// Calcule les statistiques détaillées d'un groupe (F13).
class StatsService {
  StatsService._();

  static StatsGroupe calculer(
    Groupe groupe, {
    bool inclureSoldees = true,
  }) {
    final depenses = inclureSoldees
        ? groupe.depenses
        : groupe.depenses.where((d) => !d.soldee).toList();

    final totalGeneral = depenses.fold<int>(0, (acc, d) => acc + d.montant);
    final nbNonSoldees = depenses.where((d) => !d.soldee).length;

    final Map<String, int> payeParMembre = {
      for (final m in groupe.membres) m.nom: 0,
    };
    final Map<String, int> duParMembre = {
      for (final m in groupe.membres) m.nom: 0,
    };
    final Map<String, int> parCategorieMap = {};
    final Map<String, int> parMoisMap = {};

    for (final d in depenses) {
      // 1. Par membre : payé et part due
      final mPayeur = GroupeService.trouverMembre(groupe, d.payeur.nom);
      final nomPayeur = mPayeur?.nom ?? d.payeur.nom;
      payeParMembre[nomPayeur] = (payeParMembre[nomPayeur] ?? 0) + d.montant;
      duParMembre.putIfAbsent(nomPayeur, () => 0);

      final parts = repartirDepense(d.montant, d.beneficiaires);
      for (final entry in parts.entries) {
        final mBenef = GroupeService.trouverMembre(groupe, entry.key);
        final nomCanon = mBenef?.nom ?? entry.key;
        duParMembre[nomCanon] = (duParMembre[nomCanon] ?? 0) + entry.value;
        payeParMembre.putIfAbsent(nomCanon, () => 0);
      }

      // 2. Par catégorie
      final cat = AppCategories.capitalizeCategory(d.categorie);
      parCategorieMap[cat] = (parCategorieMap[cat] ?? 0) + d.montant;

      // 3. Par mois (AAAA-MM)
      final mois = d.date.length >= 7 ? d.date.substring(0, 7) : d.date;
      parMoisMap[mois] = (parMoisMap[mois] ?? 0) + d.montant;
    }

    double pct(int montant) {
      if (totalGeneral <= 0) return 0;
      return (montant * 100.0) / totalGeneral;
    }

    final parMembre = payeParMembre.entries
        .map(
          (e) => StatEntry(
            label: e.key,
            montant: e.value,
            pourcentage: pct(e.value),
            montantSecondaire: duParMembre[e.key] ?? 0,
          ),
        )
        .toList()
      ..sort((a, b) {
        final cmp = b.montant.compareTo(a.montant);
        return cmp != 0
            ? cmp
            : a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });

    final parCategorie = parCategorieMap.entries
        .map(
          (e) => StatEntry(
            label: e.key,
            montant: e.value,
            pourcentage: pct(e.value),
          ),
        )
        .toList()
      ..sort((a, b) {
        final cmp = b.montant.compareTo(a.montant);
        return cmp != 0
            ? cmp
            : a.label.toLowerCase().compareTo(b.label.toLowerCase());
      });

    final moisCles = parMoisMap.keys.toList()..sort();
    final parMois = moisCles
        .map(
          (m) => StatEntry(
            label: m,
            montant: parMoisMap[m]!,
            pourcentage: pct(parMoisMap[m]!),
          ),
        )
        .toList();

    return StatsGroupe(
      totalGeneral: totalGeneral,
      nombreDepenses: depenses.length,
      nombreNonSoldees: nbNonSoldees,
      parMembre: parMembre,
      parCategorie: parCategorie,
      parMois: parMois,
    );
  }
}
