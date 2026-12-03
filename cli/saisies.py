#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Affichage tabulaire et assistants de saisie/validation pour le terminal."""

from datetime import datetime

from noyau import (
    Groupe,
    format_montant,
    lister_membres,
    parse_montant,
    valider_date,
    valider_montant,
)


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
# ASSISTANTS DE SAISIE INTERACTIVE
# ==============================================================================

def _afficher_liste_membres_numerotee(membres: list[str]) -> None:
    """Affiche les membres numérotés à partir de 1."""
    liste = "   ".join(f"{i}. {nom}" for i, nom in enumerate(membres, 1))
    print(f"  Membres disponibles : {liste}")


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


def _resoudre_membre_saisie(membres: list[str], entree: str) -> str:
    """Convertit un numéro (1..n) en nom de membre, ou vérifie le nom saisi."""
    texte = entree.strip()
    if texte.isdigit():
        idx = int(texte)
        if 1 <= idx <= len(membres):
            return membres[idx - 1]
        raise ValueError(
            f"Numéro de membre invalide : '{texte}' (choisissez entre 1 et {len(membres)})."
        )
    for nom in membres:
        if nom.casefold() == texte.casefold():
            return nom
    raise ValueError(f"Membre inconnu : '{texte}'.")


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


def _redemander(fonction, *args, **kwargs):
    """Rappelle la fonction de saisie tant qu'elle lève une ValueError."""
    while True:
        try:
            return fonction(*args, **kwargs)
        except ValueError as e:
            print(f"  [!] {e}")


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
