import 'validation_exception.dart';

/// Utilitaires de validation et formatage strict des dates (R1 : format AAAA-MM-JJ).
class AppDateUtils {
  AppDateUtils._();

  static final RegExp _isoPattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  /// Valide strictement une date calendaire au format AAAA-MM-JJ (équivalent datetime.strptime).
  ///
  /// Rejette notamment '2026-02-30', '01-11-2026', '2026/11/01', etc.
  static String validerDate(String dateStr) {
    final nettoye = dateStr.trim();
    final match = _isoPattern.firstMatch(nettoye);
    if (match == null) {
      throw ValidationException(
        "Date invalide : '$dateStr'. Format attendu : AAAA-MM-JJ (ex: 2026-11-01).",
      );
    }
    final annee = int.parse(match.group(1)!);
    final mois = int.parse(match.group(2)!);
    final jour = int.parse(match.group(3)!);

    if (mois < 1 || mois > 12 || jour < 1 || jour > 31) {
      throw ValidationException(
        "Date invalide : '$dateStr'. Format attendu : AAAA-MM-JJ (ex: 2026-11-01).",
      );
    }

    final dt = DateTime(annee, mois, jour);
    if (dt.year != annee || dt.month != mois || dt.day != jour) {
      throw ValidationException(
        "Date calendaire inexistante : '$dateStr'.",
      );
    }
    return toIso(dt);
  }

    /// Valide la date (format + calendrier) et refuse toute date postérieure
  /// à aujourd'hui. À utiliser pour la saisie d'une dépense.
  static String validerDateNonFuture(String dateStr) {
    final iso = validerDate(dateStr);
    final dt = parseStrict(iso);

    final maintenant = DateTime.now();
    final aujourdhui = DateTime(maintenant.year, maintenant.month, maintenant.day);

    if (dt.isAfter(aujourdhui)) {
      throw ValidationException(
        "La date ne peut pas être dans le futur : '$dateStr'. "
        "Aujourd'hui : ${toIso(aujourdhui)}.",
      );
    }
    return iso;
  }
    /// Retourne un message d'erreur si la date est invalide ou future, sinon null.
  /// Utilisable directement dans un `validator` de formulaire.
  static String? erreurDateFuture(String? saisie) {
    if (saisie == null || saisie.trim().isEmpty) return 'La date est obligatoire.';
    try {
      validerDateNonFuture(saisie);
      return null;
    } on ValidationException catch (e) {
      return e.message;
    }
  }

  /// Convertit un [DateTime] en chaîne canonique AAAA-MM-JJ.
  static String toIso(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Parse une date AAAA-MM-JJ déjà validée en [DateTime].
  static DateTime parseStrict(String dateStr) {
    final iso = validerDate(dateStr);
    final parts = iso.split('-');
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  /// Formate '2026-11-20' en '20/11/2026' pour l'affichage utilisateur.
  static String formatFr(String isoDate) {
    final match = _isoPattern.firstMatch(isoDate.trim());
    if (match == null) return isoDate;
    return '${match.group(3)}/${match.group(2)}/${match.group(1)}';
  }

  /// Formate '2026-11' en 'Nov. 2026'.
  static String formatMoisFr(String yyyyMm) {
    const moisNoms = [
      'Janv.',
      'Févr.',
      'Mars',
      'Avr.',
      'Mai',
      'Juin',
      'Juil.',
      'Août',
      'Sept.',
      'Oct.',
      'Nov.',
      'Déc.',
    ];
    final parts = yyyyMm.split('-');
    if (parts.length != 2) return yyyyMm;
    final m = int.tryParse(parts[1]);
    if (m == null || m < 1 || m > 12) return yyyyMm;
    return '${moisNoms[m - 1]} ${parts[0]}';
  }
}
