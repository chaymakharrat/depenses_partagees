import 'validation_exception.dart';

/// Utilitaires de conversion et d'affichage des montants en millimes (1 TND = 1 000 millimes).
///
/// Tous les calculs utilisent exclusivement des entiers pour garantir l'absence
/// d'erreurs d'arrondi en virgule flottante.
class MontantUtils {
  MontantUtils._();

  static final RegExp _digitsOnly = RegExp(r'^[0-9]+$');

  /// Convertit une saisie utilisateur en millimes.
  ///
  /// Accepte '.' ou ',' comme séparateur décimal, jusqu'à 3 décimales.
  /// Exemples : '90' -> 90000, '12.5' -> 12500, '12,500' -> 12500, '0.001' -> 1.
  static int parseMontant(String texte) {
    final nettoye = texte.trim().replaceAll(' ', '').replaceAll(',', '.');
    if (nettoye.isEmpty) {
      throw const ValidationException('Le montant ne peut pas être vide.');
    }
    if (nettoye.startsWith('-')) {
      throw const ValidationException('Le montant doit être positif.');
    }

    final parties = nettoye.split('.');
    if (parties.length == 1) {
      if (!_digitsOnly.hasMatch(parties[0])) {
        throw ValidationException("Format de montant invalide : '$texte'.");
      }
      return int.parse(parties[0]) * 1000;
    }
    if (parties.length == 2) {
      final entierStr = parties[0];
      final decStr = parties[1];
      if ((entierStr.isNotEmpty && !_digitsOnly.hasMatch(entierStr)) ||
          (decStr.isNotEmpty && !_digitsOnly.hasMatch(decStr))) {
        throw ValidationException("Format de montant invalide : '$texte'.");
      }
      if (entierStr.isEmpty && decStr.isEmpty) {
        throw ValidationException("Format de montant invalide : '$texte'.");
      }
      if (decStr.length > 3) {
        throw const ValidationException(
          'Maximum 3 décimales (précision au millime).',
        );
      }
      final decPad = decStr.padRight(3, '0');
      final partieEntiere = entierStr.isEmpty ? 0 : int.parse(entierStr);
      return partieEntiere * 1000 + int.parse(decPad);
    }

    throw ValidationException(
      "Format de montant invalide (plusieurs séparateurs) : '$texte'.",
    );
  }

  /// Valide que le montant en millimes est strictement positif (R2).
  static int validerMontant(int montantMillimes) {
    if (montantMillimes <= 0) {
      throw ValidationException(
        'Le montant doit être strictement positif (> 0). Reçu : $montantMillimes millimes.',
      );
    }
    return montantMillimes;
  }

  /// Formate un montant en millimes pour l'affichage : '12,500 TND' ou '-30,000 TND'.
  static String formatMontant(int millimes, {bool showPlus = false}) {
    final String signe;
    if (millimes < 0) {
      signe = '-';
    } else if (showPlus && millimes > 0) {
      signe = '+';
    } else {
      signe = '';
    }
    final valeur = millimes.abs();
    final entier = valeur ~/ 1000;
    final reste = (valeur % 1000).toString().padLeft(3, '0');
    return '$signe$entier,$reste TND';
  }

  /// Formate pour pré-remplir un champ texte de saisie : '12.5' ou '90'.
  static String formatSaisie(int millimes) {
    final valeur = millimes.abs();
    final entier = valeur ~/ 1000;
    final reste = valeur % 1000;
    if (reste == 0) {
      return entier.toString();
    }
    final dec = reste.toString().padLeft(3, '0').replaceFirst(RegExp(r'0+$'), '');
    return '$entier.$dec';
  }
}
