#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Dialogues de gestion des dépenses, filtrage, règlement et export dans le terminal."""

from datetime import datetime
from pathlib import Path

from cli.config import FICHIER_JSON
from cli.saisies import (
    _afficher_liste_membres_numerotee,
    _choisir_beneficiaires,
    _choisir_categorie,
    _choisir_membre_filtre,
    _choisir_payeur,
    _redemander,
    _saisir_date,
    _saisir_date_filtre,
    _saisir_montant,
    _saisir_statut_soldee,
    afficher_tableau_depenses,
)
from extras import (
    afficher_bilan,
    afficher_statistiques,
    exporter_bilan_csv,
    exporter_bilan_txt,
    tracer_statistiques,
)
from noyau import (
    Groupe,
    ajouter_depense,
    creer_filtre,
    filtrer_depenses,
    format_montant,
    lister_membres,
    marquer_depense_soldee,
    marquer_soldees,
    modifier_depense,
    sauvegarder_groupe,
    supprimer_depense,
    trier_depenses,
)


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
    payeur        = _redemander(_choisir_payeur, membres)
    beneficiaires = _redemander(_choisir_beneficiaires, membres, label_defaut="tous")
    categorie     = _redemander(_choisir_categorie, groupe, defaut="Général")
    description = input("  Description : ").strip()

    dep = ajouter_depense(groupe, date_s, montant_s, payeur,
                          beneficiaires, categorie, description)
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Dépense #{dep.id} enregistrée pour '{groupe.nom}' ({format_montant(dep.montant)}).")


def dialogue_modifier_depense(groupe: Groupe) -> None:
    """Dialogue pour modifier une dépense (soldée ou non) et son statut."""
    print(f"\n  [Groupe : {groupe.nom}] Modifier une dépense")

    if not groupe.depenses:
        print(f"  Aucune dépense modifiable dans le groupe '{groupe.nom}'.")
        return

    afficher_tableau_depenses(groupe.depenses, groupe.nom)
    while True:
        saisie = input("  ID de la dépense à modifier (Entrée pour annuler) : ").strip()
        if not saisie:
            print("  Annulé.")
            return
        try:
            dep_id = int(saisie)
        except ValueError:
            print("  ID invalide. Réessayez.")
            continue
        dep = next((d for d in groupe.depenses if d.id == dep_id), None)
        if dep is None:
            print(f"  Dépense #{dep_id} introuvable. Réessayez.")
            continue
        break

    membres = lister_membres(groupe)
    if not membres:
        print(f"  Aucun membre actif dans le groupe '{groupe.nom}' : ajoutez d'abord un membre.")
        return

    print("  (Laisser vide = conserver la valeur actuelle)")
    new_date = _saisir_date(dep.date)
    montant_actuel = f"{dep.montant // 1000},{dep.montant % 1000:03d}"   # ex: "12,500"
    new_montant    = _saisir_montant(montant_actuel)

    noms_actifs = {nom.casefold() for nom in membres}
    if dep.payeur.nom.casefold() not in noms_actifs or any(
        b.nom.casefold() not in noms_actifs for b in dep.beneficiaires
    ):
        print("  [!] Un ancien membre de cette dépense a été retiré du groupe : "
              "sélectionnez des membres actuels si nécessaire.")

    _afficher_liste_membres_numerotee(membres)
    new_payeur = _redemander(_choisir_payeur, membres, defaut=dep.payeur.nom)
    numeros    = {nom.casefold(): i for i, nom in enumerate(membres, 1)}
    benef_act  = ", ".join(f"{numeros.get(b.nom.casefold(), '?')}. {b.nom}" for b in dep.beneficiaires)
    new_benefs = _redemander(_choisir_beneficiaires, membres, label_defaut=benef_act)
    new_cat    = _redemander(_choisir_categorie, groupe, defaut=dep.categorie, garder_si_vide=True)
    new_desc   = input(f"  Description [{dep.description}] : ").strip() or None
    new_soldee = _saisir_statut_soldee(dep.soldee)

    dep = modifier_depense(groupe, dep_id, new_date, new_montant,
                           new_payeur, new_benefs, new_cat, new_desc, new_soldee)
    sauvegarder_groupe(groupe, FICHIER_JSON)
    statut = "soldée" if dep.soldee else "non soldée"
    print(f"  ✔ Dépense #{dep.id} modifiée pour '{groupe.nom}' ({statut}).")


def dialogue_supprimer_depense(groupe: Groupe) -> None:
    """Dialogue pour supprimer une dépense soldée."""
    print(f"\n  [Groupe : {groupe.nom}] Supprimer une dépense")
    depenses_soldees = [dep for dep in groupe.depenses if dep.soldee]
    if not depenses_soldees:
        print(f"  Aucune dépense soldée à supprimer dans le groupe '{groupe.nom}'.")
        return
    afficher_tableau_depenses(depenses_soldees, groupe.nom)
    while True:
        saisie = input("  ID de la dépense à supprimer (Entrée pour annuler) : ").strip()
        if not saisie:
            print("  Annulé.")
            return
        try:
            dep_id = int(saisie)
        except ValueError:
            print("  ID invalide. Réessayez.")
            continue
        dep = next((dep for dep in groupe.depenses if dep.id == dep_id), None)
        if dep is None:
            print(f"  Dépense #{dep_id} introuvable. Réessayez.")
            continue
        if not dep.soldee:
            print(f"  Impossible de supprimer la dépense #{dep_id} : elle n'est pas soldée. Réessayez.")
            continue
        break

    confirmation = input(
        f"  Confirmer la suppression de la dépense #{dep.id} ({format_montant(dep.montant)}) ? (o/N) : "
    ).strip().lower()
    if confirmation not in ("o", "oui"):
        print("  Annulé.")
        return

    supprimer_depense(groupe, dep_id)
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Dépense #{dep.id} ({format_montant(dep.montant)}) supprimée du groupe '{groupe.nom}'.")


def dialogue_lister_depenses(groupe: Groupe) -> None:
    """Dialogue pour lister, filtrer et trier les dépenses."""
    if not groupe.depenses:
        print(f"\n  Aucune dépense enregistrée dans le groupe '{groupe.nom}'.")
        return

    # --- Filtrage (fermeture / closure) ---
    print(f"\n  [Groupe : {groupe.nom}] Filtrer les dépenses (laisser vide = pas de filtre) :")
    cat = _redemander(_choisir_categorie, groupe, garder_si_vide=True, est_filtre=True)
    mem = _redemander(_choisir_membre_filtre, groupe)
    while True:
        debut = _saisir_date_filtre("Date de début")
        fin = _saisir_date_filtre("Date de fin  ")
        if not debut or not fin or debut <= fin:
            break
        print("  [!] La date de début doit être avant la date de fin. Réessayez.")

    filtre_fn = creer_filtre(categorie=cat, membre=mem, date_debut=debut, date_fin=fin)
    depenses_filtrees = filtrer_depenses(groupe.depenses, filtre_fn)
    print(f"  → {len(depenses_filtrees)} dépense(s) retenue(s) pour '{groupe.nom}'.")

    # --- Tri ---
    print("\n  Tri : 1=date↓  2=date↑  3=montant↓  4=montant↑  [1]")
    while True:
        choix_tri = input("  Votre choix (Entrée = 1) : ").strip() or "1"
        if choix_tri in ("1", "2", "3", "4"):
            break
        print("  [!] Choix invalide : entrez un numéro de 1 à 4.")
    cle, dec = "date", True
    if choix_tri == "2": cle, dec = "date",    False
    elif choix_tri == "3": cle, dec = "montant", True
    elif choix_tri == "4": cle, dec = "montant", False

    afficher_tableau_depenses(trier_depenses(depenses_filtrees, cle=cle, decroissant=dec), groupe.nom)


def dialogue_marquer_soldees(groupe: Groupe) -> None:
    """Règlement : toutes les dépenses non soldées, ou une seule."""
    print(f"\n  [Groupe : {groupe.nom}] Clôture / Règlement")
    non_soldees = [d for d in groupe.depenses if not d.soldee]
    if not non_soldees:
        print(f"  Aucune dépense non soldée dans le groupe '{groupe.nom}'.")
        return

    print("  1. Marquer TOUTES les dépenses non soldées comme réglées")
    print("  2. Marquer UNE seule dépense comme réglée")
    while True:
        choix = input("  Votre choix (Entrée pour annuler) : ").strip()
        if not choix:
            print("  Annulé.")
            return
        if choix in ("1", "2"):
            break
        print("  [!] Choix invalide : entrez 1 ou 2.")

    if choix == "2":
        afficher_tableau_depenses(non_soldees, groupe.nom)
        while True:
            saisie = input("  ID de la dépense réglée (Entrée pour annuler) : ").strip()
            if not saisie:
                print("  Annulé.")
                return
            try:
                dep = marquer_depense_soldee(groupe, int(saisie))
                break
            except ValueError as e:
                print(f"  [!] {e}")
        sauvegarder_groupe(groupe, FICHIER_JSON)
        print(f"  ✔ Dépense #{dep.id} marquée comme soldée.")
        return

    afficher_bilan(groupe)
    nb = len(non_soldees)
    rep = input(f"\n  Confirmer : marquer {nb} dépense(s) comme soldées ? (o/N) : ").strip().lower()
    if rep in ("o", "oui"):
        marquer_soldees(groupe)
        sauvegarder_groupe(groupe, FICHIER_JSON)
        print(f"  ✔ {nb} dépense(s) marquée(s) comme soldées. Tous les soldes sont à 0.")
    else:
        print("  Annulé.")


def dialogue_statistiques(groupe: Groupe) -> None:
    """Dialogue pour choisir le périmètre des statistiques (complet, soldées ou non soldées)."""
    if not groupe.depenses:
        print("\n  Aucune dépense enregistrée. Statistiques indisponibles.")
        return

    nb_total = len(groupe.depenses)
    nb_soldees = sum(1 for d in groupe.depenses if d.soldee)
    nb_non_soldees = nb_total - nb_soldees

    print(f"\n  [Groupe : {groupe.nom}] Périmètre des statistiques :")
    print(f"  1. Historique complet — soldées et non soldées ({nb_total})")
    print(f"  2. Dépenses soldées uniquement ({nb_soldees})")
    print(f"  3. Dépenses non soldées uniquement ({nb_non_soldees})")

    correspondance = {"1": "toutes", "2": "soldees", "3": "non_soldees"}
    while True:
        choix = input("  Votre choix [1] : ").strip() or "1"
        if choix in correspondance:
            break
        print("  [!] Choix invalide : entrez 1, 2 ou 3.")

    statut = correspondance[choix]
    #dans extras.py, la fonction afficher_statistiques() prend un paramètre "statut" pour filtrer les dépenses à afficher dans les statistiques. Le paramètre "statut" peut être "toutes", "soldees" ou "non_soldees". En fonction du choix de l'utilisateur, on appelle cette fonction avec le statut approprié pour afficher les statistiques correspondantes.
    afficher_statistiques(groupe, statut=statut)

    if (statut == "soldees" and nb_soldees == 0) or (statut == "non_soldees" and nb_non_soldees == 0):
        return

    rep = input("\n  Afficher aussi les graphiques Matplotlib ? (o/N) : ").strip().lower()
    if rep in ("o", "oui"):
        try:
            chemin = tracer_statistiques(groupe, "statistiques.png", statut=statut)
            print(f"  ✔ Graphiques enregistrés dans '{chemin}'.")
        except (ImportError, ValueError) as e:
            print(f"  [!] {e}")


def dialogue_exporter(groupe: Groupe) -> None:
    """Dialogue pour exporter le bilan (CSV ou TXT)."""
    print(f"\n  [Groupe : {groupe.nom}] Format d'exportation :")
    print("  1. Fichier CSV pour Excel / Tableur (bilan.csv)")
    print("  2. Fichier TXT texte mis en page (bilan.txt)")
    while True:
        choix = input("  Votre choix [1] : ").strip() or "1"
        if choix in ("1", "2"):
            break
        print("  [!] Choix invalide : entrez 1 ou 2.")

    if choix == "2":
        chemin = input("  Nom du fichier [bilan.txt] (extension ajoutée automatiquement) : ").strip() or "bilan.txt"
        chemin = str(Path(chemin).with_suffix(".txt"))
        exporter_bilan_txt(groupe, chemin)
        print(f"  ✔ Bilan TXT pour '{groupe.nom}' exporté dans '{chemin}'.")
    else:
        chemin = input("  Nom du fichier [bilan.csv] (extension ajoutée automatiquement) : ").strip() or "bilan.csv"
        #du module -->pathlib-->transforme le texte en objet Path
        chemin = str(Path(chemin).with_suffix(".csv"))
        exporter_bilan_csv(groupe, chemin)
        print(f"  ✔ Bilan CSV pour '{groupe.nom}' exporté dans '{chemin}'.")
