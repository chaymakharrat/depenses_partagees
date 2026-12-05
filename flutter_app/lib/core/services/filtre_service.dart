import '../models/depense.dart';
import 'date_utils.dart';
import 'validation_exception.dart';

/// Critères de tri disponibles pour la liste des dépenses (F8).
enum TriDepense {
  dateDesc('Date (récent → ancien)', 'date', true),
  dateAsc('Date (ancien → récent)', 'date', false),
  montantDesc('Montant (décroissant)', 'montant', true),
  montantAsc('Montant (croissant)', 'montant', false);

  final String label;
  final String cle;
  final bool decroissant;

  const TriDepense(this.label, this.cle, this.decroissant);
}

/// Tri (F8) et filtrage par fermetures / closures (F9).
class FiltreService {
  FiltreService._();

  /// F9 : Fabrique et retourne une fermeture (closure) `bool Function(Depense)`.
  ///
  /// - [categorie] : égalité insensible à la casse.
  /// - [membre] : correspond au payeur OU à l'un des bénéficiaires.
  /// - [dateDebut] / [dateFin] : bornes inclusives au format `AAAA-MM-JJ`.
  ///   Lève [ValidationException] si une date est invalide ou si `dateDebut > dateFin`.
  /// - [recherche] : texte libre cherché dans description, catégorie, payeur, bénéficiaires.
  /// - [soldee] : filtre optionnel sur l'état soldée / non soldée.
  static bool Function(Depense) creerFiltre({
    String? categorie,
    String? membre,
    String? dateDebut,
    String? dateFin,
    String? recherche,
    bool? soldee,
  }) {
    final catCible =
        (categorie != null && categorie.trim().isNotEmpty) ? categorie.trim().toLowerCase() : null;
    final memCible =
        (membre != null && membre.trim().isNotEmpty) ? membre.trim().toLowerCase() : null;
    final rechCible =
        (recherche != null && recherche.trim().isNotEmpty) ? recherche.trim().toLowerCase() : null;

    final DateTime? debutDt = (dateDebut != null && dateDebut.trim().isNotEmpty)
        ? AppDateUtils.parseStrict(dateDebut)
        : null;
    final DateTime? finDt = (dateFin != null && dateFin.trim().isNotEmpty)
        ? AppDateUtils.parseStrict(dateFin)
        : null;

    if (debutDt != null && finDt != null && debutDt.isAfter(finDt)) {
      throw const ValidationException(
        'La date de début ne peut pas être postérieure à la date de fin.',
      );
    }

    return (Depense dep) {
      if (catCible != null && dep.categorie.trim().toLowerCase() != catCible) {
        return false;
      }
      if (memCible != null) {
        final estPayeur = dep.payeur.nom.toLowerCase() == memCible;
        final estBenef = dep.beneficiaires.any((b) => b.nom.toLowerCase() == memCible);
        if (!estPayeur && !estBenef) {
          return false;
        }
      }
      if (debutDt != null || finDt != null) {
        final depDt = AppDateUtils.parseStrict(dep.date);
        if (debutDt != null && depDt.isBefore(debutDt)) {
          return false;
        }
        if (finDt != null && depDt.isAfter(finDt)) {
          return false;
        }
      }
      if (soldee != null && dep.soldee != soldee) {
        return false;
      }
      if (rechCible != null) {
        final match = dep.description.toLowerCase().contains(rechCible) ||
            dep.categorie.toLowerCase().contains(rechCible) ||
            dep.payeur.nom.toLowerCase().contains(rechCible) ||
            dep.beneficiaires.any((b) => b.nom.toLowerCase().contains(rechCible)) ||
            '#${dep.id}'.contains(rechCible);
        if (!match) {
          return false;
        }
      }
      return true;
    };
  }

  /// Fermeture filtrant sur une catégorie unique.
  static bool Function(Depense) filtreCategorie(String categorie) =>
      creerFiltre(categorie: categorie);

  /// Fermeture filtrant sur un membre (payeur ou bénéficiaire).
  static bool Function(Depense) filtreMembre(String membre) =>
      creerFiltre(membre: membre);

  /// Fermeture filtrant sur une période inclusive [dateDebut, dateFin].
  static bool Function(Depense) filtrePeriode({
    String? dateDebut,
    String? dateFin,
  }) =>
      creerFiltre(dateDebut: dateDebut, dateFin: dateFin);

  /// Applique la fermeture de filtrage à une liste de dépenses.
  static List<Depense> filtrerDepenses(
    List<Depense> depenses,
    bool Function(Depense) filtreFn,
  ) {
    return depenses.where(filtreFn).toList(growable: false);
  }

  /// F8 : Trie les dépenses par `'date'` ou `'montant'`.
  static List<Depense> trierDepenses(
    List<Depense> depenses, {
    String cle = 'date',
    bool decroissant = false,
  }) {
    final cleN = cle.trim().toLowerCase();
    if (cleN != 'date' && cleN != 'montant') {
      throw const ValidationException(
        "Clé de tri invalide : choisissez 'date' ou 'montant'.",
      );
    }

    final copie = List<Depense>.from(depenses);
    copie.sort((a, b) {
      final int cmp;
      if (cleN == 'date') {
        final da = AppDateUtils.parseStrict(a.date);
        final db = AppDateUtils.parseStrict(b.date);
        final cmpDate = da.compareTo(db);
        cmp = cmpDate != 0 ? cmpDate : a.id.compareTo(b.id);
      } else {
        final cmpMontant = a.montant.compareTo(b.montant);
        cmp = cmpMontant != 0 ? cmpMontant : a.id.compareTo(b.id);
      }
      return decroissant ? -cmp : cmp;
    });
    return copie;
  }
}
