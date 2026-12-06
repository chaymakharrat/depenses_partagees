#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Affichage tabulaire et assistants de saisie/validation pour le terminal."""

import shutil
import sys
import textwrap
from datetime import datetime

from extras import GRIS, _c, _titre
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

def _envelopper(texte: str, largeur: int) -> list[str]:
    """Découpe un texte sur plusieurs lignes sans jamais masquer de caractères."""
    lignes = textwrap.wrap(
        texte,
        width=max(1, largeur),
        break_long_words=True,
        break_on_hyphens=False,
    )
    return lignes or [""]


def afficher_tableau_depenses(depenses: list, nom_groupe: str = "") -> None:
    """Affiche une liste de dépenses sous forme de tableau encadré sans troncature."""
    contexte = f" — GROUPE : {nom_groupe.upper()}" if nom_groupe else ""
    if not depenses:
        print(f"\n  Aucune dépense trouvée{contexte}.")
        return

    lignes_raw = []
    for d in depenses:
        benefs = ", ".join(b.nom for b in d.beneficiaires)
        desc = d.description.strip() or "—"
        statut = "Soldée" if d.soldee else "Non soldée"
        lignes_raw.append((
            f"#{d.id}",
            d.date,
            format_montant(d.montant),
            d.payeur.nom,
            d.categorie,
            benefs,
            desc,
            statut,
            d.soldee,
        ))
    #pour chaque ligne elle calcule le nombre de caractère max pour le prendre longeur de la colonne
    w_id      = max(len("ID"),            *(len(r[0]) for r in lignes_raw))
    w_date    = max(len("Date"),          *(len(r[1]) for r in lignes_raw))
    w_montant = max(len("Montant"),       *(len(r[2]) for r in lignes_raw))
    w_payeur  = max(len("Payeur"),        *(len(r[3]) for r in lignes_raw))
    w_cat     = max(len("Catégorie"),     *(len(r[4]) for r in lignes_raw))
    w_benefs  = max(len("Bénéficiaires"), *(len(r[5]) for r in lignes_raw))
    w_desc    = max(len("Description"),   *(len(r[6]) for r in lignes_raw))
    w_statut  = max(len("Statut"),        len("Non soldée"))

    # Les bénéficiaires et descriptions peuvent être réduits si le terminal est étroit.
    # Utilise la largeur réelle du terminal, ou 160 colonnes si la sortie n'est pas interactive.
    term_w = shutil.get_terminal_size((140, 24)).columns if sys.stdout.isatty() else 160
    # Garde une marge pour les bordures et séparateurs ; évite un tableau trop étroit.
    budget_contenu = max(72, term_w - 27)
    # Ces colonnes gardent leur largeur ; seul l'espace restant est partagé entre bénéficiaires et description.
    largeur_fixes = w_id + w_date + w_montant + w_payeur + w_cat + w_statut
    # Réserve au moins 20 caractères aux deux colonnes flexibles.
    dispo_flex = max(20, budget_contenu - largeur_fixes)
    if w_benefs + w_desc > dispo_flex:
        # Si une colonne tient dans la moitié disponible, on réduit seulement l'autre.
        if w_benefs <= dispo_flex // 2:
            w_desc = max(10, dispo_flex - w_benefs)
        elif w_desc <= dispo_flex // 2:
            w_benefs = max(10, dispo_flex - w_desc)
        else:
            # Sinon, on répartit l'espace au prorata des largeurs initiales.
            ratio = w_benefs / (w_benefs + w_desc)
            w_benefs = max(10, int(dispo_flex * ratio))
            w_desc = max(10, dispo_flex - w_benefs)

    # L'ordre doit rester identique à celui des titres et des cellules affichées plus bas.
    largeurs = [w_id, w_date, w_montant, w_payeur, w_cat, w_benefs, w_desc, w_statut]
    titres = ["ID", "Date", "Montant", "Payeur", "Catégorie", "Bénéficiaires", "Description", "Statut"]

    def _ligne_bord(gauche: str, milieu: str, droite: str) -> str:
        # Dessine une bordure horizontale avec un espace intérieur de chaque côté des cellules.
        segments = ("─" * (w + 2) for w in largeurs)
        return "  " + _c(gauche + milieu.join(segments) + droite, GRIS)

    sep_v = _c("│", GRIS)

    def _assembler_ligne(cellules: list[str]) -> str:
        # Assemble les valeurs d'une ligne en les séparant par les bordures verticales.
        return "  " + sep_v + " " + f" {sep_v} ".join(cellules) + " " + sep_v

    # Prépare le résumé affiché au-dessus du tableau.
    total = sum(d.montant for d in depenses)
    nb_non_soldees = sum(1 for d in depenses if not d.soldee)
    resume = (
        f"  {_titre(f'DÉPENSES{contexte}', 45)}  "
        + _c(f"({len(depenses)} dépense(s), {nb_non_soldees} non soldée(s), "
             f"total : {format_montant(total)})", GRIS)
    )

    # Aligne chaque titre avec la largeur correspondante de sa colonne.
    entete_cells = [
        _titre(f"{titres[0]:<{w_id}}", 45),
        _titre(f"{titres[1]:<{w_date}}", 45),
        _titre(f"{titres[2]:>{w_montant}}", 45),
        _titre(f"{titres[3]:<{w_payeur}}", 45),
        _titre(f"{titres[4]:<{w_cat}}", 45),
        _titre(f"{titres[5]:<{w_benefs}}", 45),
        _titre(f"{titres[6]:<{w_desc}}", 45),
        _titre(f"{titres[7]:<{w_statut}}", 45),
    ]

    # Les bénéficiaires et descriptions longues occupent plusieurs lignes du tableau.
    lignes_enveloppees = []
    a_multiligne = False
    for id_s, date_s, mont_s, pay_s, cat_s, ben_s, desc_s, stat_s, est_soldee in lignes_raw:
        ben_lines = _envelopper(ben_s, w_benefs)
        desc_lines = _envelopper(desc_s, w_desc)
        hauteur = max(len(ben_lines), len(desc_lines))
        if hauteur > 1:
            a_multiligne = True
        lignes_enveloppees.append((
            id_s, date_s, mont_s, pay_s, cat_s, ben_lines, desc_lines, stat_s, est_soldee, hauteur
        ))

    # Affiche le résumé, la bordure supérieure, les titres et la séparation sous l'en-tête.
    print(f"\n{resume}")
    print(_ligne_bord("┌", "┬", "┐"))
    print(_assembler_ligne(entete_cells))
    print(_ligne_bord("├", "┼", "┤"))
    for idx, (id_s, date_s, mont_s, pay_s, cat_s, ben_lines, desc_lines, stat_s, est_soldee, hauteur) in enumerate(lignes_enveloppees):
        for k in range(hauteur):
            # À chaque ligne, prend le morceau correspondant ou une cellule vide si le texte est fini.
            ben_k = ben_lines[k] if k < len(ben_lines) else ""
            desc_k = desc_lines[k] if k < len(desc_lines) else ""
            if k == 0:
                # Les autres informations n'apparaissent qu'au début de la dépense.
                stat_col = _c(f"{stat_s:<{w_statut}}", 41 if est_soldee else 208, gras=True)
                cells = [
                    _c(f"{id_s:<{w_id}}", 39),
                    f"{date_s:<{w_date}}",
                    _c(f"{mont_s:>{w_montant}}", 255, gras=True),
                    f"{pay_s:<{w_payeur}}",
                    f"{cat_s:<{w_cat}}",
                    f"{ben_k:<{w_benefs}}",
                    f"{desc_k:<{w_desc}}",
                    stat_col,
                ]
            else:
                cells = [
                    " " * w_id,
                    " " * w_date,
                    " " * w_montant,
                    " " * w_payeur,
                    " " * w_cat,
                    f"{ben_k:<{w_benefs}}",
                    f"{desc_k:<{w_desc}}",
                    " " * w_statut,
                ]
            print(_assembler_ligne(cells))
        # Ajoute une séparation entre les dépenses lorsque le tableau comporte du texte sur plusieurs lignes.
        if a_multiligne and idx < len(lignes_enveloppees) - 1:
            print(_ligne_bord("├", "┼", "┤"))
    print(_ligne_bord("└", "┴", "┘"))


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


def _saisir_statut_soldee(actuel: bool) -> bool:
    """Demande le statut soldée/non soldée (Entrée conserve la valeur actuelle)."""
    libelle = "Soldée" if actuel else "Non soldée"
    defaut_code = "o" if actuel else "n"
    while True:
        rep = input(
            f"  Dépense soldée ? (o=oui / n=non) [{libelle}, Entrée={defaut_code}] : "
        ).strip().lower()
        if not rep:
            return actuel
        if rep in ("o", "oui", "s", "soldee", "soldée"):
            return True
        if rep in ("n", "non", "ns"):
            return False
        print("  [!] Réponse invalide : entrez 'o' (soldée) ou 'n' (non soldée).")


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
