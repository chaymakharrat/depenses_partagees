import '../models/depense.dart';
import '../models/groupe.dart';
import '../models/membre.dart';
import 'date_utils.dart';
import 'montant_utils.dart';
import 'validation_exception.dart';

/// Opérations métier pures (sans I/O ni UI) sur un [Groupe] : F1 à F7, R1 à R5.
class GroupeService {
  GroupeService._();

  /// F1 : Crée un nouveau groupe vide avec validation du nom.
  static Groupe creerGroupe(String nom) {
    final nettoye = nom.trim();
    if (nettoye.isEmpty) {
      throw const ValidationException('Le nom du groupe ne peut pas être vide.');
    }
    return Groupe(nom: nettoye, membres: const [], depenses: const [], prochainId: 1);
  }

  /// Renomme un groupe existant.
  static Groupe renommerGroupe(Groupe groupe, String nouveauNom) {
    final nettoye = nouveauNom.trim();
    if (nettoye.isEmpty) {
      throw const ValidationException('Le nom du groupe ne peut pas être vide.');
    }
    return groupe.copyWith(nom: nettoye);
  }

  /// Recherche un membre dans le groupe (insensible à la casse).
  static Membre? trouverMembre(Groupe groupe, String nom) {
    final cherche = nom.trim().toLowerCase();
    for (final m in groupe.membres) {
      if (m.nom.toLowerCase() == cherche) {
        return m;
      }
    }
    return null;
  }

  /// R4 : Valide qu'un nom de membre est non vide et unique (casse ignorée).
  static String validerNomMembre(Groupe groupe, String nom) {
    final nettoye = nom.trim();
    if (nettoye.isEmpty) {
      throw const ValidationException('Le nom du membre ne peut pas être vide.');
    }
    if (trouverMembre(groupe, nettoye) != null) {
      throw ValidationException(
        "Le membre '$nettoye' existe déjà dans le groupe (la casse est ignorée).",
      );
    }
    return nettoye;
  }

  /// F2 : Ajoute un membre après validation R4.
  static Groupe ajouterMembre(Groupe groupe, String nom) {
    final nomValide = validerNomMembre(groupe, nom);
    return groupe.copyWith(
      membres: [...groupe.membres, Membre(nomValide)],
    );
  }

  /// R5 : Vérifie qu'un membre peut être supprimé (aucune dépense non soldée).
  static Membre verifierSuppressionMembre(Groupe groupe, String nom) {
    final membre = trouverMembre(groupe, nom);
    if (membre == null) {
      throw ValidationException("Membre '$nom' introuvable dans le groupe.");
    }

    for (final d in groupe.depenses) {
      if (d.soldee) continue;
      if (d.payeur == membre || d.beneficiaires.any((b) => b == membre)) {
        throw ValidationException(
          "Impossible de supprimer '${membre.nom}' : il figure dans la dépense "
          "non soldée #${d.id}. Réglez d'abord les virements.",
        );
      }
    }
    return membre;
  }

  /// F3 : Supprime un membre après contrôle R5.
  static Groupe supprimerMembre(Groupe groupe, String nom) {
    final membre = verifierSuppressionMembre(groupe, nom);
    return groupe.copyWith(
      membres: groupe.membres.where((m) => m != membre).toList(),
    );
  }

  /// F4 : Retourne la liste des noms de membres du groupe.
  static List<String> listerMembres(Groupe groupe) {
    return groupe.membres.map((m) => m.nom).toList(growable: false);
  }

  /// R3 : Valide le payeur et les bénéficiaires (membres du groupe, >= 1 bénéficiaire).
  static ({Membre payeur, List<Membre> beneficiaires}) validerMembresDepense(
    Groupe groupe,
    String payeurNom,
    List<String> beneficiairesNoms,
  ) {
    final mPayeur = trouverMembre(groupe, payeurNom);
    if (mPayeur == null) {
      throw ValidationException(
        "Payeur inconnu : '$payeurNom'. Il doit être membre du groupe.",
      );
    }
    if (beneficiairesNoms.isEmpty) {
      throw const ValidationException(
        'Une dépense doit comporter au moins un bénéficiaire.',
      );
    }

    final List<Membre> mBenefs = [];
    final Set<String> vus = {};
    for (final b in beneficiairesNoms) {
      final mBenef = trouverMembre(groupe, b);
      if (mBenef == null) {
        throw ValidationException(
          "Bénéficiaire inconnu : '$b'. Il doit être membre du groupe.",
        );
      }
      final key = mBenef.nom.toLowerCase();
      if (vus.add(key)) {
        mBenefs.add(mBenef);
      }
    }
    return (payeur: mPayeur, beneficiaires: mBenefs);
  }

  /// F5 : Ajoute une dépense avec validations R1, R2, R3.
  ///
  /// Si [beneficiaires] est null, tous les membres du groupe sont bénéficiaires
  /// à parts égales par défaut. [montantInput] accepte un [int] (millimes) ou une [String].
  static ({Groupe groupe, Depense depense}) ajouterDepense({
    required Groupe groupe,
    required String date,
    required Object montantInput,
    required String payeur,
    List<String>? beneficiaires,
    String categorie = 'Général',
    String description = '',
  }) {
    final dateValide = AppDateUtils.validerDateNonFuture(date);
    //final dateValide = AppDateUtils.validerDate(date);
    final int montantMillimes = _extraireMontant(montantInput);
    MontantUtils.validerMontant(montantMillimes);

    final List<String> listeBenefNoms;
    if (beneficiaires == null) {
      if (groupe.membres.isEmpty) {
        throw const ValidationException('Le groupe ne contient aucun membre.');
      }
      listeBenefNoms = groupe.membres.map((m) => m.nom).toList();
    } else {
      if (beneficiaires.isEmpty) {
        throw const ValidationException('Au moins un bénéficiaire est requis.');
      }
      listeBenefNoms = beneficiaires;
    }

    final validMembres = validerMembresDepense(groupe, payeur, listeBenefNoms);
    final catPropre = categorie.trim().isEmpty ? 'Général' : categorie.trim();
    final descPropre = description.trim();

    final dep = Depense(
      id: groupe.prochainId,
      date: dateValide,
      montant: montantMillimes,
      payeur: validMembres.payeur,
      beneficiaires: validMembres.beneficiaires,
      categorie: catPropre,
      description: descPropre,
      soldee: false,
    );

    final updated = groupe.copyWith(
      depenses: [...groupe.depenses, dep],
      prochainId: groupe.prochainId + 1,
    );
    return (groupe: updated, depense: dep);
  }

  /// F6 : Modifie une dépense existante par son ID avec re-validation complète.
  static ({Groupe groupe, Depense depense}) modifierDepense({
    required Groupe groupe,
    required int depenseId,
    String? date,
    Object? montantInput,
    String? payeur,
    List<String>? beneficiaires,
    String? categorie,
    String? description,
    bool? soldee,
  }) {
    final index = groupe.depenses.indexWhere((d) => d.id == depenseId);
    if (index == -1) {
      throw ValidationException('Dépense #$depenseId introuvable.');
    }

    final existante = groupe.depenses[index];
    final newDate = (date != null && date.trim() != existante.date)
    ? AppDateUtils.validerDateNonFuture(date)
    : existante.date;
    
    //final newDate = date != null ? AppDateUtils.validerDateNonFuture(date) : existante.date;
    //final newDate = date != null ? AppDateUtils.validerDate(date) : existante.date;

    final int newMontant;
    if (montantInput != null) {
      newMontant = _extraireMontant(montantInput);
      MontantUtils.validerMontant(newMontant);
    } else {
      newMontant = existante.montant;
    }

    final newPayeurNom = payeur ?? existante.payeur.nom;
    final newBenefsNoms =
        beneficiaires ?? existante.beneficiaires.map((b) => b.nom).toList();
    final validMembres = validerMembresDepense(groupe, newPayeurNom, newBenefsNoms);

    final newCat = categorie != null
        ? (categorie.trim().isEmpty ? 'Général' : categorie.trim())
        : existante.categorie;
    final newDesc = description != null ? description.trim() : existante.description;

    final modifiee = existante.copyWith(
      date: newDate,
      montant: newMontant,
      payeur: validMembres.payeur,
      beneficiaires: validMembres.beneficiaires,
      categorie: newCat,
      description: newDesc,
      soldee: soldee ?? existante.soldee,
    );

    final nouvellesDepenses = List<Depense>.from(groupe.depenses);
    nouvellesDepenses[index] = modifiee;

    return (
      groupe: groupe.copyWith(depenses: nouvellesDepenses),
      depense: modifiee,
    );
  }

  /// F7 : Supprime une dépense par son identifiant unique.
  static Groupe supprimerDepense(Groupe groupe, int depenseId) {
    final index = groupe.depenses.indexWhere((d) => d.id == depenseId);
    if (index == -1) {
      throw ValidationException('Dépense #$depenseId introuvable.');
    }
    final nouvelles = List<Depense>.from(groupe.depenses)..removeAt(index);
    return groupe.copyWith(depenses: nouvelles);
  }

  /// Passe toutes les dépenses non soldées à `soldee = true`.
  static ({Groupe groupe, int nbMarquees}) marquerSoldees(Groupe groupe) {
    var count = 0;
    final nouvelles = groupe.depenses.map((d) {
      if (!d.soldee) {
        count++;
        return d.copyWith(soldee: true);
      }
      return d;
    }).toList();

    return (groupe: groupe.copyWith(depenses: nouvelles), nbMarquees: count);
  }

  static int _extraireMontant(Object montantInput) {
    if (montantInput is int) {
      return montantInput;
    }
    if (montantInput is String) {
      return MontantUtils.parseMontant(montantInput);
    }
    throw const ValidationException(
      'Type de montant invalide : attendu entier (millimes) ou texte.',
    );
  }
}
