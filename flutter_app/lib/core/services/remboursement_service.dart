import 'dart:math';
import '../models/groupe.dart';
import '../models/remboursement.dart';
import 'bilan_service.dart';
import 'montant_utils.dart';
import 'nom_utils.dart';

typedef ResultatRemboursement = ({Remboursement? remboursement, String? erreur});

class RemboursementService {
  RemboursementService._();

  /// Soldes des dépenses + remboursements non archivés.
  /// Celui qui rembourse voit son solde monter, celui qui reçoit le voit baisser :
  /// la somme reste donc nulle.
  static Map<String, int> soldesNets(Groupe g, List<Remboursement> rs) {
    final soldes = Map<String, int>.from(BilanService.calculerSoldes(g));
    String cle(String nom) => NomUtils.trouver(soldes.keys, nom) ?? nom;
    for (final r in rs) {
      if (r.archive) continue;
      final de = cle(r.de);
      final a = cle(r.a);
      soldes[de] = (soldes[de] ?? 0) + r.montant;
      soldes[a] = (soldes[a] ?? 0) - r.montant;
    }
    return soldes;
  }

  /// "30", "12,5", "0.001" -> millimes. Null si invalide (max 3 décimales).
  static int? parserMontant(String saisie) {
    final s = saisie.trim().replaceAll(' ', '').replaceAll(',', '.');
    final m = RegExp(r'^(\d+)(?:\.(\d{1,3}))?$').firstMatch(s);
    if (m == null) return null;
    final entier = int.parse(m.group(1)!);
    final frac = int.parse((m.group(2) ?? '').padRight(3, '0'));
    return entier * 1000 + frac;
  }

  /// Millimes -> texte de saisie : 40000 -> "40", 40500 -> "40.5".
  static String formaterSaisie(int millimes) {
    final frac = (millimes % 1000).toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
    return frac.isEmpty ? '${millimes ~/ 1000}' : '${millimes ~/ 1000}.$frac';
  }

  static ResultatRemboursement creer({
    required Groupe groupe,
    required List<Remboursement> existants,
    required String de,
    required String a,
    required String montant,
    required String date,
    String note = '',
  }) {
    ResultatRemboursement err(String m) => (remboursement: null, erreur: m);

    final noms = groupe.membres.map((m) => m.nom);
    final payeur = NomUtils.trouver(noms, de);
    final benef = NomUtils.trouver(noms, a);
    if (payeur == null || benef == null) return err('Choisissez les deux membres.');
    if (NomUtils.identiques(payeur, benef)) {
      return err('Le payeur et le bénéficiaire doivent être différents.');
    }

    final m = parserMontant(montant);
    if (m == null || m <= 0) return err('Montant invalide.');

    // Garde-fou : on ne peut pas rembourser plus que la dette restante
    // (évite les fautes de frappe : 3000 au lieu de 30).
    final soldes = soldesNets(groupe, existants);
    int solde(String n) => soldes[NomUtils.trouver(soldes.keys, n) ?? n] ?? 0;
    final plafond = min(-solde(payeur), solde(benef));
    if (plafond <= 0) return err('$payeur ne doit rien à $benef pour le moment.');
    if (m > plafond) {
      return err('Maximum : ${MontantUtils.formatMontant(plafond)}.');
    }

    final id = existants.isEmpty ? 1 : existants.map((r) => r.id).reduce(max) + 1;
    return (
      remboursement: Remboursement(
        id: id,
        date: date,
        montant: m,
        de: payeur,
        a: benef,
        note: NomUtils.nettoyer(note),
      ),
      erreur: null,
    );
  }
}