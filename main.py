#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
main.py — Point d'entrée et menu interactif de l'application Dépenses Partagées.

Structure du projet :
    noyau.py      → Classes de données + toute la logique métier
    extras.py     → Statistiques, graphiques en barres, export CSV/TXT
    test_noyau.py → Suite de tests unitaires (14 tests)
    main.py       → Menu interactif (ce fichier)

Lancement :
    python main.py          → démarre l'application
    python test_noyau.py    → lance les tests
"""

import os
from datetime import datetime
from noyau import valider_date, parse_montant, valider_montant

from noyau import (
    Groupe,
    ajouter_depense,
    ajouter_membre,
    calculer_soldes,
    charger_groupe,
    creer_filtre,
    creer_groupe,
    filtrer_depenses,
    format_montant,
    lister_groupes_disponibles,
    lister_membres,
    marquer_soldees,
    modifier_depense,
    nom_fichier_groupe,
    sauvegarder_groupe,
    supprimer_depense,
    supprimer_membre,
    trier_depenses,
    verifier_soldes,
    groupe_existe,
    normaliser_nom_groupe,
)
from extras import (
    afficher_bilan,
    afficher_statistiques,
    exporter_bilan_csv,
    exporter_bilan_txt,
)
from web import exporter_dashboard_html

# Chemin absolu garanti vers groupe.json (évite tout problème de répertoire de lancement)
REPERTOIRE_COURANT = os.path.dirname(os.path.abspath(__file__))
FICHIER_JSON = os.path.join(REPERTOIRE_COURANT, "groupe.json")


# ==============================================================================
# AFFICHAGE
# ==============================================================================

def afficher_tableau_depenses(depenses: list, nom_groupe: str = "") -> None:
    """Affiche une liste de dépenses sous forme de tableau lisible."""
    contexte = f" — GROUPE : {nom_groupe.upper()}" if nom_groupe else ""
    if not depenses:
        print(f"\n  Aucune dépense trouvée{contexte}.")
        return

    lignes_prep = []
    for d in depenses:
        benefs = ", ".join(b.nom for b in d.beneficiaires)
        marque = " [soldée]" if d.soldee else ""
        desc = f"{d.description}{marque}"
        lignes_prep.append((d, benefs, desc))

    w_payeur = max(13, *(len(d.payeur.nom) for d, _, _ in lignes_prep))
    w_cat    = max(13, *(len(d.categorie) for d, _, _ in lignes_prep))
    w_benefs = max(18, *(len(benefs) for _, benefs, _ in lignes_prep))
    w_desc   = max(len("Description"), *(len(desc) for _, _, desc in lignes_prep))

    entete = (f"  {'ID':<4} {'Date':<12} {'Montant':>13} {'Payeur':<{w_payeur}} "
              f"{'Catégorie':<{w_cat}} {'Bénéficiaires':<{w_benefs}} Description")
    largeur_totale = max(100, len(entete) - len("Description") + w_desc)
    sep = "-" * largeur_totale

    print(f"\n  DÉPENSES{contexte}")
    print(sep)
    print(entete)
    print(sep)
    for d, benefs, desc in lignes_prep:
        print(f"  #{d.id:<3} {d.date:<12} {format_montant(d.montant):>13} "
              f"{d.payeur.nom:<{w_payeur}} {d.categorie:<{w_cat}} "
              f"{benefs:<{w_benefs}} {desc}")
    print(sep)


# ==============================================================================
# DIALOGUES DE SAISIE (un par fonctionnalité)
# ==============================================================================

def dialogue_ajouter_membre(groupe: Groupe) -> None:
    """Dialogue pour ajouter un membre."""
    print(f"\n  [Groupe : {groupe.nom}]")
    nom = input("  Nom du nouveau membre : ").strip()
    nouveau = ajouter_membre(groupe, nom)
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Membre '{nouveau.nom}' ajouté au groupe '{groupe.nom}'.")


def dialogue_supprimer_membre(groupe: Groupe) -> None:
    """Dialogue pour supprimer un membre (refusé s'il a des dépenses non soldées)."""
    print(f"\n  [Groupe : {groupe.nom}]")
    membres = lister_membres(groupe)
    if not membres:
        print(f"  Aucun membre dans le groupe '{groupe.nom}'.")
        return
    print(f"  Membres actuels : {', '.join(membres)}")
    nom = input("  Nom du membre à supprimer : ").strip()
    supprime = supprimer_membre(groupe, nom)   # lève ValueError si dépense non soldée
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Membre '{supprime.nom}' supprimé du groupe '{groupe.nom}'.")


def _afficher_liste_membres_numerotee(membres: list[str]) -> None:
    """Affiche les membres numérotés à partir de 1."""
    liste = "   ".join(f"{i}. {nom}" for i, nom in enumerate(membres, 1))
    print(f"  Membres disponibles : {liste}")


def _resoudre_membre_saisie(membres: list[str], entree: str) -> str:
    """Convertit un numéro (1..n) en nom de membre, ou conserve le nom saisi."""
    texte = entree.strip()
    if texte.isdigit():
        idx = int(texte)
        if 1 <= idx <= len(membres):
            return membres[idx - 1]
        raise ValueError(
            f"Numéro de membre invalide : '{texte}' (choisissez entre 1 et {len(membres)})."
        )
    return texte


def _choisir_payeur(membres: list[str], defaut: str | None = None) -> str | None:
    """Demande le payeur via numéro (ou nom). Retourne None si Entrée avec defaut."""
    if defaut is None:
        rep = input("  Numéro du payeur (ou nom) : ").strip()
        if not rep:
            raise ValueError("Le payeur ne peut pas être vide.")
        return _resoudre_membre_saisie(membres, rep)
    rep = input(f"  Payeur [{defaut}] (numéro/nom) : ").strip()
    return _resoudre_membre_saisie(membres, rep) if rep else None


def _choisir_beneficiaires(membres: list[str], label_defaut: str = "tous") -> list[str] | None:
    """Demande les bénéficiaires par numéros séparés par virgule (Entrée = défaut)."""
    rep = input(f"  Bénéficiaires (numéros séparés par virgule) [défaut : {label_defaut}] : ").strip()
    if not rep:
        return None
    elements = [e.strip() for e in rep.split(",") if e.strip()]
    if not elements:
        return None
    return [_resoudre_membre_saisie(membres, e) for e in elements]


def _choisir_categorie(
    groupe: Groupe,
    defaut: str = "Général",
    garder_si_vide: bool = False,
    est_filtre: bool = False,
) -> str | None:
    """Propose les catégories existantes du groupe par numéro ou laisse saisir un nom."""
    categories: list[str] = []
    vus: set[str] = set()
    for d in groupe.depenses:
        c = d.categorie.strip().capitalize() or "Général"
        if c.casefold() not in vus:
            vus.add(c.casefold())
            categories.append(c)
    categories.sort(key=str.casefold)

    if categories:
        liste = "   ".join(f"{i}. {c}" for i, c in enumerate(categories, 1))
        print(f"  Catégories existantes : {liste}")
        if est_filtre:
            invite = "  Catégorie (numéro, nom, ou Entrée = pas de filtre) : "
        else:
            invite = f"  Catégorie (numéro, nouvelle saisie, ou Entrée = {defaut}) : "
        rep = input(invite).strip()
        if not rep:
            return None if (garder_si_vide or est_filtre) else defaut
        if rep.isdigit():
            idx = int(rep)
            if 1 <= idx <= len(categories):
                return categories[idx - 1]
            raise ValueError(
                f"Numéro de catégorie invalide : '{rep}' (choisissez entre 1 et {len(categories)})."
            )
        return rep

    invite = "  Catégorie (Entrée = pas de filtre) : " if est_filtre else f"  Catégorie [défaut : {defaut}] : "
    rep = input(invite).strip()
    if not rep:
        return None if (garder_si_vide or est_filtre) else defaut
    return rep


def _choisir_membre_filtre(groupe: Groupe) -> str | None:
    """Propose les membres (actifs et historiques) par numéro ou nom (Entrée = pas de filtre)."""
    membres: list[str] = []
    vus: set[str] = set()
    for nom in lister_membres(groupe):
        if nom.casefold() not in vus:
            vus.add(nom.casefold())
            membres.append(nom)
    for d in groupe.depenses:
        for personne in [d.payeur, *d.beneficiaires]:
            nom = personne.nom.strip()
            if nom and nom.casefold() not in vus:
                vus.add(nom.casefold())
                membres.append(nom)

    if membres:
        _afficher_liste_membres_numerotee(membres)
        rep = input("  Membre (numéro, nom, ou Entrée = pas de filtre) : ").strip()
        if not rep:
            return None
        return _resoudre_membre_saisie(membres, rep)

    return input("  Membre (payeur ou bénéficiaire) : ").strip() or None

def _saisir_date(defaut: str) -> str:
    """Redemande la date jusqu'à ce qu'elle soit valide."""
    while True:
        rep = input(f"  Date AAAA-MM-JJ [défaut : {defaut}] : ").strip() or defaut
        try:
            return valider_date(rep)
        except ValueError as e:
            print(f"  [!] {e}")


def _saisir_montant(defaut: str | None = None) -> str:
    """Redemande le montant jusqu'à ce qu'il soit valide (Entrée = défaut si fourni)."""
    while True:
        if defaut:
            rep = input(f"  Montant en TND [défaut : {defaut}] : ").strip() or defaut
        else:
            rep = input("  Montant en TND (ex: 12.5 ou 12,500) : ").strip()
        try:
            valider_montant(parse_montant(rep))
            return rep
        except ValueError as e:
            print(f"  [!] {e}")

def dialogue_ajouter_depense(groupe: Groupe) -> None:
    """Dialogue pour saisir et enregistrer une dépense."""
    print(f"\n  [Groupe : {groupe.nom}] Nouvelle dépense")
    if not groupe.membres:
        print(f"  Ajoutez d'abord des membres au groupe '{groupe.nom}' avant d'enregistrer une dépense.")
        return

    membres = lister_membres(groupe)
    date_def = datetime.now().strftime("%Y-%m-%d")
    date_s    = _saisir_date(date_def)
    montant_s = _saisir_montant()

    _afficher_liste_membres_numerotee(membres)
    payeur = _choisir_payeur(membres)
    beneficiaires = _choisir_beneficiaires(membres, label_defaut="tous")
    categorie = _choisir_categorie(groupe, defaut="Général")
    description = input("  Description : ").strip()

    dep = ajouter_depense(groupe, date_s, montant_s, payeur,
                          beneficiaires, categorie, description)
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Dépense #{dep.id} enregistrée pour '{groupe.nom}' ({format_montant(dep.montant)}).")


def dialogue_modifier_depense(groupe: Groupe) -> None:
    """Dialogue pour modifier une dépense NON soldée."""
    print(f"\n  [Groupe : {groupe.nom}] Modifier une dépense")

    modifiables = [d for d in groupe.depenses if not d.soldee]
    if not modifiables:
        print(f"  Aucune dépense modifiable dans le groupe '{groupe.nom}' "
              f"(les dépenses soldées ne peuvent plus être modifiées).")
        return

    afficher_tableau_depenses(modifiables, groupe.nom)
    try:
        dep_id = int(input("  ID de la dépense à modifier : ").strip())
    except ValueError:
        print("  ID invalide.")
        return

    dep = next((d for d in modifiables if d.id == dep_id), None)
    if not dep:
        print(f"  Dépense #{dep_id} introuvable parmi les dépenses modifiables.")
        return

    membres = lister_membres(groupe)
    print("  (Laisser vide = conserver la valeur actuelle)")
    new_date = _saisir_date(dep.date)
    montant_actuel = f"{dep.montant // 1000},{dep.montant % 1000:03d}"   # ex: "12,500"
    new_montant    = _saisir_montant(montant_actuel)

    _afficher_liste_membres_numerotee(membres)
    new_payeur   = _choisir_payeur(membres, defaut=dep.payeur.nom)
    numeros      = {nom.casefold(): i for i, nom in enumerate(membres, 1)}
    benef_act    = ", ".join(f"{numeros.get(b.nom.casefold(), '?')}. {b.nom}" for b in dep.beneficiaires)
    new_benefs   = _choisir_beneficiaires(membres, label_defaut=benef_act)
    new_cat      = _choisir_categorie(groupe, defaut=dep.categorie, garder_si_vide=True)
    new_desc     = input(f"  Description [{dep.description}] : ").strip() or None

    dep = modifier_depense(groupe, dep_id, new_date, new_montant,
                           new_payeur, new_benefs, new_cat, new_desc)
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Dépense #{dep.id} modifiée pour '{groupe.nom}'.")


def dialogue_supprimer_depense(groupe: Groupe) -> None:
    """Dialogue pour supprimer une dépense."""
    print(f"\n  [Groupe : {groupe.nom}] Supprimer une dépense")
    if not groupe.depenses:
        print(f"  Aucune dépense à supprimer dans le groupe '{groupe.nom}'.")
        return
    afficher_tableau_depenses(groupe.depenses, groupe.nom)
    try:
        dep_id = int(input("  ID de la dépense à supprimer : ").strip())
    except ValueError:
        print("  ID invalide.")
        return
    dep = supprimer_depense(groupe, dep_id)
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Dépense #{dep.id} ({format_montant(dep.montant)}) supprimée du groupe '{groupe.nom}'.")


def _saisir_date_filtre(libelle: str) -> str | None:
    """Date optionnelle pour le filtre (les dates futures sont acceptées)."""
    while True:
        rep = input(f"  {libelle} AAAA-MM-JJ : ").strip()
        if not rep:
            return None
        try:
            return datetime.strptime(rep, "%Y-%m-%d").strftime("%Y-%m-%d")
        except ValueError:
            print("  [!] Date invalide. Format attendu : AAAA-MM-JJ (ex: 2026-11-01).")
def dialogue_lister_depenses(groupe: Groupe) -> None:
    """Dialogue pour lister, filtrer et trier les dépenses."""
    if not groupe.depenses:
        print(f"\n  Aucune dépense enregistrée dans le groupe '{groupe.nom}'.")
        return

    # --- Filtrage (fermeture / closure) ---
    print(f"\n  [Groupe : {groupe.nom}] Filtrer les dépenses (laisser vide = pas de filtre) :")
    cat   = _choisir_categorie(groupe, garder_si_vide=True, est_filtre=True)
    mem   = _choisir_membre_filtre(groupe)
    debut = _saisir_date_filtre("Date de début")
    fin   = _saisir_date_filtre("Date de fin  ")
    if debut and fin and debut > fin:
        print("  [!] La date de début doit être avant la date de fin.")
        return

    filtre_fn = creer_filtre(categorie=cat, membre=mem, date_debut=debut, date_fin=fin)
    depenses_filtrees = filtrer_depenses(groupe.depenses, filtre_fn)
    print(f"  → {len(depenses_filtrees)} dépense(s) retenue(s) pour '{groupe.nom}'.")

    # --- Tri ---
    print("\n  Tri : 1=date↓  2=date↑  3=montant↓  4=montant↑  [1]")
    choix_tri = input("  Votre choix : ").strip() or "1"
    cle, dec = "date", True
    if choix_tri == "2": cle, dec = "date",    False
    elif choix_tri == "3": cle, dec = "montant", True
    elif choix_tri == "4": cle, dec = "montant", False

    afficher_tableau_depenses(trier_depenses(depenses_filtrees, cle=cle, decroissant=dec), groupe.nom)


def dialogue_marquer_soldees(groupe: Groupe) -> None:
    """« J'ai réglé les virements » : passe toutes les dépenses à soldée (après confirmation)."""
    print(f"\n  [Groupe : {groupe.nom}] Clôture / Règlement")
    nb = sum(1 for d in groupe.depenses if not d.soldee)
    if nb == 0:
        print(f"  Aucune dépense non soldée dans le groupe '{groupe.nom}'.")
        return
    afficher_bilan(groupe)
    rep = input(f"\n  Confirmer pour '{groupe.nom}' : marquer {nb} dépense(s) comme soldées ? (o/N) : ").strip().lower()
    if rep in ("o", "oui"):
        marquer_soldees(groupe)
        sauvegarder_groupe(groupe, FICHIER_JSON)
        print(f"  ✔ {nb} dépense(s) marquée(s) comme soldées pour '{groupe.nom}'. Tous les soldes sont à 0.")
    else:
        print("  Annulé.")


def dialogue_exporter(groupe: Groupe) -> None:
    """Dialogue pour exporter le bilan (CSV, TXT ou Dashboard HTML)."""
    print(f"\n  [Groupe : {groupe.nom}] Format d'exportation :")
    print("  1. Fichier CSV pour Excel / Tableur (bilan.csv)")
    print("  2. Fichier TXT texte mis en page (bilan.txt)")
    print("  3. Tableau de bord Web interactif (dashboard.html)")
    choix = input("  Votre choix [1] : ").strip() or "1"
    if choix == "2":
        chemin = input("  Nom du fichier [bilan.txt] : ").strip() or "bilan.txt"
        exporter_bilan_txt(groupe, chemin)
        print(f"  ✔ Bilan TXT pour '{groupe.nom}' exporté dans '{chemin}'.")
    elif choix == "3":
        chemin = input("  Nom du fichier [dashboard.html] : ").strip() or "dashboard.html"
        exporter_dashboard_html(groupe, chemin, ouvrir=True)
        print(f"  ✔ Tableau de bord Web généré pour '{groupe.nom}' et ouvert dans votre navigateur : '{chemin}'.")
    else:
        chemin = input("  Nom du fichier [bilan.csv] : ").strip() or "bilan.csv"
        exporter_bilan_csv(groupe, chemin)
        print(f"  ✔ Bilan CSV pour '{groupe.nom}' exporté dans '{chemin}'.")


def dialogue_creer_groupe(groupe_actuel: Groupe) -> Groupe:
    """Dialogue pour créer un nouveau groupe vide (F1)."""
    dossier_groupes = os.path.join(REPERTOIRE_COURANT, "groupes")
    os.makedirs(dossier_groupes, exist_ok=True)
    sauvegarder_groupe(groupe_actuel, nom_fichier_groupe(groupe_actuel.nom, dossier_groupes))

    nom = input("  Nom du nouveau groupe (ex: Colocation, Voyage...) : ").strip()
    nouveau_groupe = creer_groupe(nom)   # 1re lettre majuscule, le reste en minuscules

    if groupe_existe(nouveau_groupe.nom, dossier_groupes):
        raise ValueError(
            f"Un groupe nommé '{nouveau_groupe.nom}' existe déjà (la casse est ignorée)."
        )

    sauvegarder_groupe(nouveau_groupe, nom_fichier_groupe(nouveau_groupe.nom, dossier_groupes))
    sauvegarder_groupe(nouveau_groupe, FICHIER_JSON)
    print(f"  ✔ Nouveau groupe '{nouveau_groupe.nom}' créé et actif.")
    return nouveau_groupe


def dialogue_changer_groupe(groupe_actuel: Groupe) -> Groupe:
    """Permet de basculer vers un autre groupe existant."""
    dossier_groupes = os.path.join(REPERTOIRE_COURANT, "groupes")
    os.makedirs(dossier_groupes, exist_ok=True)
    # Sauvegarde du groupe en cours avant de changer
    sauvegarder_groupe(groupe_actuel, nom_fichier_groupe(groupe_actuel.nom, dossier_groupes))
    sauvegarder_groupe(groupe_actuel, FICHIER_JSON)

    dispos = lister_groupes_disponibles(dossier_groupes)
    if not dispos:
        print("  Aucun autre groupe disponible dans le dossier 'groupes'.")
        return groupe_actuel

    print("\n  Groupes enregistrés :")
    for i, (nom_g, chemin) in enumerate(dispos, 1):
        actif = " (actuellement ouvert)" if nom_g.casefold() == groupe_actuel.nom.casefold() else ""
        print(f"   {i}. {nom_g}{actif}")

    rep = input("\n  Numéro du groupe à ouvrir (Entrée pour annuler) : ").strip()
    if not rep:
        return groupe_actuel

    try:
        idx = int(rep) - 1
        if 0 <= idx < len(dispos):
            nom_choisi, chemin_choisi = dispos[idx]
            nouveau = charger_groupe(chemin_choisi)
            sauvegarder_groupe(nouveau, FICHIER_JSON)
            print(f"  ✔ Groupe actif basculé sur : '{nouveau.nom}' ({len(nouveau.membres)} membres, {len(nouveau.depenses)} dépenses).")
            return nouveau
        else:
            print("  Numéro invalide.")
    except ValueError:
        print("  Entrée invalide.")

    return groupe_actuel


def dialogue_renommer_groupe(groupe: Groupe) -> None:
    """Dialogue pour renommer le groupe actuel (nom unique, mis en forme)."""
    dossier_groupes = os.path.join(REPERTOIRE_COURANT, "groupes")
    os.makedirs(dossier_groupes, exist_ok=True)
    ancien_fichier = nom_fichier_groupe(groupe.nom, dossier_groupes)

    nom = normaliser_nom_groupe(input(f"  Nouveau nom pour '{groupe.nom}' : "))

    if groupe_existe(nom, dossier_groupes, ignorer=groupe.nom):
        raise ValueError(f"Un groupe nommé '{nom}' existe déjà (la casse est ignorée).")

    groupe.nom = nom
    sauvegarder_groupe(groupe, FICHIER_JSON)
    nouveau_fichier = nom_fichier_groupe(groupe.nom, dossier_groupes)
    sauvegarder_groupe(groupe, nouveau_fichier)
    if os.path.exists(ancien_fichier) and ancien_fichier != nouveau_fichier:
        try:
            os.remove(ancien_fichier)
        except OSError:
            pass
    print(f"  ✔ Groupe renommé en '{groupe.nom}'.")


# ==============================================================================
# MENU PRINCIPAL
# ==============================================================================

def afficher_menu(groupe: Groupe) -> None:
    """Affiche le menu principal avec toutes les fonctionnalités F1 à F16."""
    soldes = calculer_soldes(groupe)
    equilibre = "✔ Équilibré" if verifier_soldes(soldes) else "✖ Déséquilibré"
    nb_non_soldees = sum(1 for d in groupe.depenses if not d.soldee)
    print("\n" + "=" * 58)
    print(f"  DÉPENSES PARTAGÉES — GROUPE : {groupe.nom.upper()}")
    print(f"  {len(groupe.membres)} membre(s) | "
          f"{len(groupe.depenses)} dépense(s) ({nb_non_soldees} non soldée(s)) | {equilibre}")
    print("=" * 58)
    print("  GESTION DU GROUPE")
    print("   1. Créer un nouveau groupe")
    print("   2. Changer de groupe actif (ouvrir un groupe existant)")
    print("   3. Renommer le groupe actuel")
    print("  MEMBRES")
    print("   4. Lister les membres")
    print("   5. Ajouter un membre")
    print("   6. Supprimer un membre")
    print("  DÉPENSES")
    print("   7. Lister / filtrer / trier les dépenses")
    print("   8. Ajouter une dépense")
    print("   9. Modifier une dépense")
    print("  10. Supprimer une dépense")
    print("  BILAN & RÈGLEMENT")
    print("  11. Consulter soldes et plan de règlement")
    print("  12. Statistiques et graphiques textuels")
    print("  13. Marquer les dépenses comme réglées (soldées)")
    print("  EXPORT & WEB")
    print("  14. Exporter le bilan (CSV / TXT / HTML)")
    print("  15. Ouvrir le tableau de bord Web (dashboard.html)")
    print("  16. Lancer la suite de tests unitaires")
    print("   0. Quitter")
    print("=" * 58)


def boucle_principale() -> None:
    """Boucle principale : charge les données, affiche le menu, gère les actions."""
    dossier_groupes = os.path.join(REPERTOIRE_COURANT, "groupes")
    os.makedirs(dossier_groupes, exist_ok=True)

    # Chargement ou création du groupe
    if os.path.exists(FICHIER_JSON):
        try:
            groupe = charger_groupe(FICHIER_JSON)
            print(f"\n  Groupe '{groupe.nom}' chargé "
                  f"({len(groupe.membres)} membres, {len(groupe.depenses)} dépenses).")
        except Exception as e:
            print(f"  Erreur de chargement : {e} → nouveau groupe créé.")
            groupe = creer_groupe("Colocation")
            sauvegarder_groupe(groupe, FICHIER_JSON)
    else:
        print("=== APPLICATION DÉPENSES PARTAGÉES ===")
        nom = input("Nom du groupe [Colocation] : ").strip() or "Colocation"
        groupe = creer_groupe(nom)
        sauvegarder_groupe(groupe, FICHIER_JSON)
        print(f"  Groupe '{groupe.nom}' créé.")

    # S'assurer que le groupe actif est aussi sauvegardé dans groupes/
    sauvegarder_groupe(groupe, nom_fichier_groupe(groupe.nom, dossier_groupes))

    while True:
        try:
            afficher_menu(groupe)
            choix = input("  Votre choix (0–16) : ").strip()

            if choix == "0":
                sauvegarder_groupe(groupe, FICHIER_JSON)
                sauvegarder_groupe(groupe, nom_fichier_groupe(groupe.nom, dossier_groupes))
                print("  Données sauvegardées. Au revoir !")
                break

            elif choix == "1":
                groupe = dialogue_creer_groupe(groupe)

            elif choix == "2":
                groupe = dialogue_changer_groupe(groupe)

            elif choix == "3":
                dialogue_renommer_groupe(groupe)

            elif choix == "4":
                membres = lister_membres(groupe)
                if membres:
                    soldes = calculer_soldes(groupe)
                    print(f"\n  Membres du groupe '{groupe.nom}' ({len(membres)}) :")
                    for i, m in enumerate(membres, 1):
                        print(f"    {i}. {m:<15} ({format_montant(soldes.get(m, 0))})")
                else:
                    print("  Aucun membre dans ce groupe.")

            elif choix == "5":
                dialogue_ajouter_membre(groupe)

            elif choix == "6":
                dialogue_supprimer_membre(groupe)

            elif choix == "7":
                dialogue_lister_depenses(groupe)

            elif choix == "8":
                dialogue_ajouter_depense(groupe)

            elif choix == "9":
                dialogue_modifier_depense(groupe)

            elif choix == "10":
                dialogue_supprimer_depense(groupe)

            elif choix == "11":
                afficher_bilan(groupe)

            elif choix == "12":
                afficher_statistiques(groupe)

            elif choix == "13":
                dialogue_marquer_soldees(groupe)

            elif choix == "14":
                dialogue_exporter(groupe)

            elif choix == "15":
                exporter_dashboard_html(groupe, "dashboard.html", ouvrir=True)
                print("  ✔ Tableau de bord Web généré et ouvert dans votre navigateur !")

            elif choix == "16":
                from test_noyau import lancer_tous_les_tests
                lancer_tous_les_tests()

            else:
                print("  Choix invalide. Entrez un numéro entre 0 et 16.")

        except (KeyboardInterrupt, EOFError):
            print("\n\n  Interruption. Sauvegarde automatique...")
            sauvegarder_groupe(groupe, FICHIER_JSON)
            sauvegarder_groupe(groupe, nom_fichier_groupe(groupe.nom, dossier_groupes))
            print("  À bientôt !")
            break
        except ValueError as e:
            print(f"\n  [!] {e}")
        except Exception as e:
            print(f"\n  [!] Erreur inattendue : {type(e).__name__}: {e}")


# ==============================================================================
# POINT D'ENTRÉE
# ==============================================================================

if __name__ == "__main__":
    boucle_principale()