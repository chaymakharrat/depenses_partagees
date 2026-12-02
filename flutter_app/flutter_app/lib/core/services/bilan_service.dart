import '../models/groupe.dart';
import '../models/virement.dart';
import 'groupe_service.dart';
import 'repartition_service.dart';

/// Calcul des soldes (F10), vérification de somme nulle (F11 / R6) et
/// algorithme glouton de règlement minimal (F12).
class BilanService {
  BilanService._();

  /// F10 : Calcule le solde de chaque membre en millimes (`total payé - total dû`).
  ///
  /// Par défaut, seules les dépenses non soldées sont incluses.
  /// Les soldes ne sont jamais stockés et sont toujours recalculés à la demande.
  static Map<String, int> calculerSoldes(
    Groupe groupe, {
    bool inclureSoldees = false,
  }) {
    final Map<String, int> soldes = {
      for (final m in groupe.membres) m.nom: 0,
    };

    for (final depense in groupe.depenses) {
      if (depense.soldee && !inclureSoldees) {
        continue;
      }

      final mPayeur = GroupeService.trouverMembre(groupe, depense.payeur.nom);
      final nomPayeur = mPayeur?.nom ?? depense.payeur.nom;
      soldes[nomPayeur] = (soldes[nomPayeur] ?? 0) + depense.montant;

      final parts = repartirDepense(depense.montant, depense.beneficiaires);
      for (final entry in parts.entries) {
        final mBenef = GroupeService.trouverMembre(groupe, entry.key);
        final nomCanon = mBenef?.nom ?? entry.key;
        soldes[nomCanon] = (soldes[nomCanon] ?? 0) - entry.value;
      }
    }

    return soldes;
  }

  /// Accès insensible à la casse dans une map de soldes.
  static int? soldePourMembre(Map<String, int> soldes, String nom) {
    final cible = nom.trim().toLowerCase();
    for (final entry in soldes.entries) {
      if (entry.key.toLowerCase() == cible) {
        return entry.value;
      }
    }
    return null;
  }

  /// F11 / R6 : Vérifie que la somme des soldes est nulle (tolérance 0,01 TND = 10 millimes).
  static bool verifierSoldes(
    Map<String, int> soldes, {
    int toleranceMillimes = 10,
  }) {
    final somme = soldes.values.fold<int>(0, (acc, v) => acc + v);
    return somme.abs() <= toleranceMillimes;
  }

  /// F12 : Algorithme glouton `regler(soldes)`.
  ///
  /// Apparie à chaque étape le plus grand débiteur au plus grand créditeur
  /// (départagés par ordre alphabétique insensible à la casse pour un résultat
  /// déterministe). Produit au plus `max(0, n - 1)` virements.
  static List<Virement> regler(Map<String, int> soldes) {
    final debiteurs = <String, int>{
      for (final e in soldes.entries)
        if (e.value < 0) e.key: -e.value,
    };
    final crediteurs = <String, int>{
      for (final e in soldes.entries)
        if (e.value > 0) e.key: e.value,
    };

    final List<Virement> virements = [];

    while (debiteurs.isNotEmpty && crediteurs.isNotEmpty) {
      final dNom = _meilleurActeur(debiteurs);
      final cNom = _meilleurActeur(crediteurs);

      final du = debiteurs[dNom]!;
      final aRecevoir = crediteurs[cNom]!;
      final montant = du < aRecevoir ? du : aRecevoir;

      virements.add(
        Virement(debiteur: dNom, crediteur: cNom, montant: montant),
      );

      final resteD = du - montant;
      final resteC = aRecevoir - montant;
      if (resteD == 0) {
        debiteurs.remove(dNom);
      } else {
        debiteurs[dNom] = resteD;
      }
      if (resteC == 0) {
        crediteurs.remove(cNom);
      } else {
        crediteurs[cNom] = resteC;
      }
    }

    return virements;
  }

  static String _meilleurActeur(Map<String, int> acteurs) {
    final cles = acteurs.keys.toList();
    cles.sort((a, b) {
      final cmpMontant = acteurs[b]!.compareTo(acteurs[a]!);
      if (cmpMontant != 0) return cmpMontant;
      final cmpAlpha = a.toLowerCase().compareTo(b.toLowerCase());
      return cmpAlpha != 0 ? cmpAlpha : a.compareTo(b);
    });
    return cles.first;
  }
}
