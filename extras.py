#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
extras.py — Statistiques, graphiques et exportation du bilan.

Fonctionnalités :
    F13 : afficher_statistiques() — total par membre (payé et part due),
          par catégorie (avec %), par mois ; barres COLORÉES dans le terminal.
          tracer_statistiques()   — mêmes statistiques en figure Matplotlib
                                    (3 graphiques + export PNG).
    F15 : generer_bilan_texte()  — synthèse complète (soldes + virements)
          afficher_bilan()       — affichage à l'écran
          exporter_bilan_txt()   — export en fichier .txt
          exporter_bilan_csv()   — export en fichier .csv (UTF-8 avec BOM)

Dépend uniquement de noyau.py (aucune entrée utilisateur ici).
"""

import csv
import os
import sys
from collections import defaultdict

from noyau import (
    Groupe,
    calculer_soldes,
    format_montant,
    regler,
    repartir_depense,
    trouver_membre,
    verifier_soldes,
)


# ==============================================================================
# COULEURS ANSI (terminal)
# ==============================================================================

# Active le traitement des codes ANSI dans le terminal Windows 10+ (sans effet ailleurs)
if os.name == "nt":
    os.system("")

# Couleurs désactivées si la sortie n'est pas un terminal ou si NO_COLOR est défini
COULEUR_ACTIVE = sys.stdout.isatty() and "NO_COLOR" not in os.environ

# Palette sobre (bleu acier unique + gris neutres)
PALETTE = [39, 208, 41, 205, 220, 141, 45, 203]
ACCENT = 75
GRIS = 240
GRIS_LABEL = 246
BLANC = 255

# Caractères de remplissage fin : de 0/8 à 8/8 d'une cellule
_DEMI_BLOCS = " ▏▎▍▌▋▊▉█"


def _c(texte: str, code: int, gras: bool = False) -> str:
    """Colorie un texte (code couleur 256). Sans effet si les couleurs sont désactivées."""
    # Les couleurs s'activent si le programme est lancé dans un terminal interactif.
    if not COULEUR_ACTIVE:
        return texte
    style = "1;" if gras else ""
    return f"\033[{style}38;5;{code}m{texte}\033[0m"


def _titre(texte: str, code: int = 45) -> str:
    """Titre de section en gras coloré."""
    return _c(texte, code, gras=True)


# ==============================================================================
# F13 — STATISTIQUES ET GRAPHIQUES EN BARRES
# ==============================================================================

def dessiner_barre(valeur: int, valeur_max: int, largeur_max: int = 20) -> str:
    """Jauge simple sans couleur (conservée pour compatibilité avec les tests)."""
    if valeur_max <= 0 or valeur <= 0:
        return "▱" * largeur_max
    nb = min(largeur_max, max(1, (valeur * largeur_max) // valeur_max))
    return "▰" * nb + "▱" * (largeur_max - nb)


def dessiner_barre_coloree(valeur: int, valeur_max: int,
                           largeur_max: int = 24, couleur: int = ACCENT) -> str:
    """Barre horizontale sobre avec piste discrète (ex: ━━━━━━━━━━──────────)."""
    if valeur_max <= 0 or valeur <= 0:
        return _c("─" * largeur_max, GRIS)

    pleines = min(largeur_max, max(1, (valeur * largeur_max + valeur_max // 2) // valeur_max))
    vide = largeur_max - pleines
    return _c("━" * pleines, couleur) + _c("─" * vide, GRIS)


_LIBELLES_STATUT = {
    "toutes": "Historique complet",
    "soldees": "Dépenses soldées uniquement",
    "non_soldees": "Dépenses non soldées uniquement",
}


def _filtrer_depenses_statut(groupe: Groupe, statut: str = "toutes") -> list:
    """Retourne les dépenses du groupe selon le filtre ('toutes', 'soldees', 'non_soldees')."""
    if statut == "toutes":
        return list(groupe.depenses)
    if statut == "soldees":
        return [d for d in groupe.depenses if d.soldee]
    if statut == "non_soldees":
        return [d for d in groupe.depenses if not d.soldee]
    raise ValueError(
        "Filtre de statut invalide : choisissez 'toutes', 'soldees' ou 'non_soldees'."
    )


def _calculer_stats(groupe: Groupe, statut: str = "toutes") -> dict:
    """Calcule toutes les statistiques (utilisé par le terminal ET par Matplotlib).

    Retourne un dict avec : total, paye (par membre), du (par membre),
    categories, mois, depenses. Tous les montants sont en millimes.
    """
    depenses = _filtrer_depenses_statut(groupe, statut)
    paye: dict[str, int] = {m.nom: 0 for m in groupe.membres}
    du: dict[str, int] = {m.nom: 0 for m in groupe.membres}

    for d in depenses:
        m_p = trouver_membre(groupe, d.payeur)
        nom = m_p.nom if m_p else d.payeur.nom
        paye[nom] = paye.get(nom, 0) + d.montant
        du.setdefault(nom, 0)

        for nom_b, part in repartir_depense(d.montant, d.beneficiaires).items():
            m_b = trouver_membre(groupe, nom_b)
            nom_c = m_b.nom if m_b else nom_b
            du[nom_c] = du.get(nom_c, 0) + part
            paye.setdefault(nom_c, 0)

    categories: dict[str, int] = defaultdict(int)
    mois: dict[str, int] = defaultdict(int)
    for d in depenses:
        categories[d.categorie.strip().capitalize() or "Général"] += d.montant
        mois[d.date[:7]] += d.montant

    return {
        "total": sum(d.montant for d in depenses),
        "paye": paye,
        "du": du,
        "categories": dict(categories),
        "mois": dict(mois),
        "depenses": depenses,
    }


def _pct_str(montant: int, total: int) -> str:
    """Pourcentage arrondi au dixième, calculé en entiers."""
    if total <= 0:
        return "0.0%"
    dixieme = (montant * 1000 + total // 2) // total
    return f"{dixieme // 10}.{dixieme % 10}%"


def afficher_statistiques(groupe: Groupe, statut: str = "toutes") -> None:
    """F13 : Affiche les statistiques détaillées dans un style sobre et structuré.

    `statut` : 'toutes' (historique complet), 'soldees', ou 'non_soldees'.
    Les anciens membres (supprimés après règlement) restent visibles dans
    « par membre » : les statistiques portent sur les dépenses sélectionnées,
    donc les totaux restent égaux à 100 %.
    """
    s = _calculer_stats(groupe, statut=statut)
    depenses = s["depenses"]
    if not depenses:
        precision = {"toutes": "", "soldees": " soldée", "non_soldees": " non soldée"}[statut]
        print(f"\n  Aucune dépense{precision} enregistrée. Statistiques indisponibles.")
        return

    total = s["total"]
    nb = len(depenses)
    moyenne = total // nb
    largeur = 78
    trait_haut = _c("─" * largeur, GRIS)
    sep_meta = _c(" │ ", GRIS)
    libelle_filtre = _LIBELLES_STATUT[statut]

    if statut == "toutes":
        nb_non_soldees = sum(1 for d in depenses if not d.soldee)
        detail_nb = _c(f"({nb_non_soldees} non soldée(s))", GRIS_LABEL)
    else:
        detail_nb = _c(f"sur {len(groupe.depenses)}", GRIS_LABEL)

    print("\n  " + trait_haut)
    print(
        "  "
        + _c(f"STATISTIQUES — GROUPE : {groupe.nom.upper()}", BLANC, gras=True)
        + "  "
        + _c(f"[{libelle_filtre}]", ACCENT)
    )
    print(
        f"  {_c('Dépenses :', GRIS_LABEL)} {_c(str(nb), BLANC, gras=True)} {detail_nb}"
        f"{sep_meta}{_c('Total :', GRIS_LABEL)} {_c(format_montant(total), BLANC, gras=True)}"
        f"{sep_meta}{_c('Moyenne :', GRIS_LABEL)} {_c(format_montant(moyenne), BLANC, gras=True)}"
    )
    print("  " + trait_haut)

    # --- Par membre ---
    ordre_m = sorted(s["paye"].items(), key=lambda x: (-x[1], x[0].casefold()))
    w_m = max(len("Membre"), *(len(n) for n, _ in ordre_m))
    w_mont_m = max(
        len("Payé"),
        len("Dû"),
        #! * déplie les résultats du générateur et les transmet comme arguments séparés-->c'est a dire le contenu
        *(len(format_montant(m)) for _, m in ordre_m),
        *(len(format_montant(s["du"].get(n, 0))) for n, _ in ordre_m),
    )
    max_m = max(s["paye"].values(), default=0)
    a_anciens = False

    print("\n  " + _c("PAR MEMBRE", ACCENT, gras=True))
    print("  " + _c(f"{'Membre':<{w_m}}   {'Payé':>{w_mont_m}}   {'Part':>6}   {'Dû':>{w_mont_m}}   {'Répartition'}", GRIS_LABEL))
    print("  " + _c(f"{'─' * w_m}   {'─' * w_mont_m}   {'─' * 6}   {'─' * w_mont_m}   {'─' * 20}", GRIS))
    for nom, m in ordre_m:
        du = s["du"].get(nom, 0)
        ancien = trouver_membre(groupe, nom) is None
        a_anciens = a_anciens or ancien
        suffixe = _c("  (ancien membre)", GRIS_LABEL) if ancien else ""
        print(
            f"  {nom:<{w_m}}   {format_montant(m):>{w_mont_m}}   {_pct_str(m, total):>6}   "
            f"{format_montant(du):>{w_mont_m}}   {dessiner_barre_coloree(m, max_m, 20, ACCENT)}{suffixe}"
        )
    if a_anciens:
        print("  " + _c("Note : les anciens membres retirés après règlement restent inclus dans l'historique.", GRIS_LABEL))

    # --- Par catégorie & par mois (largeurs harmonisées) ---
    ordre_c = sorted(s["categories"].items(), key=lambda x: (-x[1], x[0].casefold()))
    ordre_mois = sorted(s["mois"].items())
    w_cm = max(
        12,
        len("Catégorie"),
        *(len(c) for c, _ in ordre_c),
        *(len(mois) for mois, _ in ordre_mois),
    )
    w_mont_cm = max(
        len("Montant"),
        *(len(format_montant(m)) for _, m in ordre_c),
        *(len(format_montant(m)) for _, m in ordre_mois),
    )
    max_c = max(s["categories"].values(), default=0)

    print("\n  " + _c("PAR CATÉGORIE", ACCENT, gras=True))
    print("  " + _c(f"{'Catégorie':<{w_cm}}   {'Montant':>{w_mont_cm}}   {'Part':>6}   {'Répartition'}", GRIS_LABEL))
    print("  " + _c(f"{'─' * w_cm}   {'─' * w_mont_cm}   {'─' * 6}   {'─' * 22}", GRIS))
    for cat, m in ordre_c:
        print(
            f"  {cat:<{w_cm}}   {format_montant(m):>{w_mont_cm}}   {_pct_str(m, total):>6}   "
            f"{dessiner_barre_coloree(m, max_c, 22, ACCENT)}"
        )

    # --- Par mois ---
    max_mois = max(s["mois"].values(), default=0)

    print("\n  " + _c("PAR MOIS", ACCENT, gras=True))
    print("  " + _c(f"{'Mois':<{w_cm}}   {'Montant':>{w_mont_cm}}   {'Part':>6}   {'Répartition'}", GRIS_LABEL))
    print("  " + _c(f"{'─' * w_cm}   {'─' * w_mont_cm}   {'─' * 6}   {'─' * 22}", GRIS))
    for mois, m in ordre_mois:
        print(
            f"  {mois:<{w_cm}}   {format_montant(m):>{w_mont_cm}}   {_pct_str(m, total):>6}   "
            f"{dessiner_barre_coloree(m, max_mois, 22, ACCENT)}"
        )

    print("\n  " + trait_haut)


def tracer_statistiques(groupe: Groupe, chemin: str = "statistiques.png",
                        afficher: bool = True, statut: str = "toutes") -> str:
    """F13 (bonus) : trace les statistiques avec Matplotlib (3 graphiques) et exporte un PNG.

    `statut` : 'toutes' (historique complet), 'soldees', ou 'non_soldees'.
    - Par membre : barres groupées « payé » / « dû »
    - Par catégorie : barres horizontales avec pourcentage
    - Par mois : barres verticales
    Retourne le chemin du PNG. Lève ImportError si matplotlib n'est pas installé.
    """
    try:
        import matplotlib
        if not afficher:
            #avec Agg, Matplotlib dessine en mémoire et enregistre seulement une image PNG, sans ouvrir de fenêtre
            matplotlib.use("Agg")
        import matplotlib.pyplot as plt
    except ImportError as e:
        raise ImportError(
            "Matplotlib n'est pas installé. Installez-le avec : pip install matplotlib"
        ) from e

    s = _calculer_stats(groupe, statut=statut)
    if not s["depenses"]:
        raise ValueError("Aucune dépense correspondante. Graphiques indisponibles.")

    total = s["total"]
    tnd = lambda millimes: millimes / 1000          # millimes -> TND pour l'affichage

    #ax1, ax2, ax3 = 3 cases côte à côte (1 ligne, 3 colonnes), chacune contient un graphique
    #figsize=(16, 5) = largeur 16, hauteur 5 (en pouces)
    fig, (ax1, ax2, ax3) = plt.subplots(1, 3, figsize=(16, 5))
    fig.suptitle(
        f"Statistiques — {groupe.nom} [{_LIBELLES_STATUT[statut]}] "
        f"(total : {format_montant(total)})",
        fontsize=14, fontweight="bold",
    )

    # 1) Par membre : payé vs dû (barres groupées)
    noms = sorted(s["paye"], key=str.casefold)
    pos = list(range(len(noms)))
    larg = 0.38
    paye = [tnd(s["paye"][n]) for n in noms]
    du = [tnd(s["du"].get(n, 0)) for n in noms]
    # Dessine les barres des montants payés, décalées vers la gauche pour chaque membre.
    b1 = ax1.bar([p - larg / 2 for p in pos], paye, larg, label="Payé", color="#2a9d8f")
    # Dessine les barres des montants dus, décalées vers la droite à côté des montants payés.
    #les barres sont verticales, donc on utilise ax1.bar() avec les positions x et les hauteurs y
    b2 = ax1.bar([p + larg / 2 for p in pos], du, larg, label="Dû", color="#e76f51")
    # Affiche la valeur de chaque barre « Payé » avec une décimale et une petite police.
    ax1.bar_label(b1, fmt="%.1f", fontsize=8)
    # Affiche la valeur de chaque barre « Dû » avec une décimale et une petite police.
    ax1.bar_label(b2, fmt="%.1f", fontsize=8)
    # Place un repère horizontal à chaque position de membre.
    ax1.set_xticks(pos)
    # Affiche le nom des membres sous les barres, incliné pour éviter les chevauchements.
    ax1.set_xticklabels(noms, rotation=30, ha="right")
    # Indique que l'axe vertical représente des montants en dinars tunisiens.
    ax1.set_ylabel("TND")
    # Donne un titre au graphique des montants par membre.
    ax1.set_title("Par membre")
    # Affiche la légende qui distingue les montants payés et dus.
    ax1.legend()

    # 2) Par catégorie : barres horizontales + pourcentage
    cats = sorted(s["categories"].items(), key=lambda x: x[1])      # petit -> grand
    valeurs_c = [tnd(m) for _, m in cats]
    couleurs = [plt.cm.tab10(i % 10) for i in range(len(cats))]
    # Dessine les barres horizontales pour chaque catégorie avec les couleurs spécifiées.==>barh
    barres = ax2.barh([c for c, _ in cats], valeurs_c, color=couleurs, edgecolor="black")
    ax2.bar_label(barres, labels=[f"{v:.1f}  ({_pct_str(m, total)})"
                                  for v, (_, m) in zip(valeurs_c, cats)], fontsize=8, padding=3)
    ax2.set_xlabel("TND")
    ax2.set_title("Par catégorie")
    ax2.margins(x=0.25)

    # 3) Par mois : barres verticales
    mois = sorted(s["mois"])
    # Récupère le total de chaque mois, dans le même ordre que la liste « mois ».
    valeurs_m = [tnd(s["mois"][m]) for m in mois]
    # Dessine une barre par mois : contrairement au graphique des membres, il n'y a qu'une série à afficher.
    b3 = ax3.bar(mois, valeurs_m, color="#457b9d", edgecolor="black")
    ax3.bar_label(b3, fmt="%.1f", fontsize=8)
    ax3.set_ylabel("TND")
    ax3.set_title("Par mois")
    #incline de 45° les textes sous l'axe horizontal
    ax3.tick_params(axis="x", rotation=45)
    # 1. on arrange la mise en page
    fig.tight_layout()
    #chemin : le nom du fichier, ici "statistiques.png"-->enregistre la figure dans le fichier PNG avec une résolution de 200 dpi
    fig.savefig(chemin, dpi=200)
    if afficher:
        #ici matplotlib va afficher la figure dans une fenêtre interactive
        #il itulise son backend interactif (probablement TkAgg ou QtAgg) et affiche la fenêtre
        plt.show()
    else:
        plt.close(fig)
    return chemin


# ==============================================================================
# F14 — BILAN DE RÈGLEMENT (texte, TXT, CSV)
# ==============================================================================

def generer_bilan_texte(groupe: Groupe) -> str:
    """Génère la synthèse complète des soldes individuels et du plan de règlement.

    Les soldes portent sur les dépenses non soldées uniquement.
    """
    soldes = calculer_soldes(groupe)
    equilibre = verifier_soldes(soldes)
    virements = regler(soldes)
    nb_non_soldees = sum(1 for d in groupe.depenses if not d.soldee)

    lignes = [
        "=" * 62,
        f"  BILAN DE RÈGLEMENT — {groupe.nom.upper()}",
        "=" * 62,
        f"  Dépenses non soldées prises en compte : {nb_non_soldees} "
        f"sur {len(groupe.depenses)}",
        "",
        "  ── SOLDES INDIVIDUELS ──────────────────────────────────────",
    ]

    for nom, solde in sorted(soldes.items(), key=lambda x: x[0].casefold()):
        statut = "Créditeur ✚" if solde > 0 else ("Débiteur  ✖" if solde < 0 else "Équilibré ○")
        lignes.append(f"  {nom:<15} {format_montant(solde):>12}   {statut}")

    somme = sum(soldes.values())
    lignes.append(f"\n  Somme de contrôle : {format_montant(somme)}  "
                  f"{'✔ Équilibrée' if equilibre else '✖ DÉSÉQUILIBRÉE'}")

    lignes.append("\n  ── PLAN DE RÈGLEMENT (VIREMENTS SUGGÉRÉS) ───────────────")
    if not virements:
        lignes.append("  Aucun virement nécessaire (tous les membres sont à l'équilibre).")
    else:
        for i, v in enumerate(virements, 1):
            debiteur, crediteur, montant_v = v   # tuple (débiteur, créditeur, montant)
            lignes.append(
                f"  {i}. {debiteur} → {crediteur}  :  {format_montant(montant_v)}"
            )
        max_v = max(0, len(groupe.membres) - 1)
        lignes.append(f"\n  Nombre de virements : {len(virements)} (≤ {max_v})")

    lignes.append("=" * 62)
    return "\n".join(lignes)


def afficher_bilan(groupe: Groupe) -> None:
    """Affiche le bilan de règlement à l'écran."""
    print("\n" + generer_bilan_texte(groupe))


def exporter_bilan_txt(groupe: Groupe, chemin: str = "bilan.txt") -> str:
    """F14 : Exporte le bilan complet au format texte brut (.txt)."""
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(generer_bilan_texte(groupe))
    return chemin


def exporter_bilan_csv(groupe: Groupe, chemin: str = "bilan.csv") -> str:
    """F14 : Exporte soldes et virements au format CSV.

    Encodage UTF-8 avec BOM (utf-8-sig) : Excel affiche ainsi correctement
    les accents (Débiteur, Créditeur...).
    """
    soldes = calculer_soldes(groupe)
    virements = regler(soldes)

    #newline="" -->ne touche pas aux retours à la ligne : il laisse le module csv s'en occuper seul
    with open(chemin, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.writer(f, delimiter=";")
        #writer.writerow -->ecrit cette ligne en le transformant en style csv
        writer.writerow(["Section", "Membre / Débiteur", "Créditeur",
                         "Montant (millimes)", "Montant formaté"])
        for nom, solde in sorted(soldes.items(), key=lambda x: x[0].casefold()):
            writer.writerow(["Solde", nom, "", solde, format_montant(solde)])
        for v in virements:
            debiteur, crediteur, montant_v = v
            writer.writerow(["Virement", debiteur, crediteur,
                             montant_v, format_montant(montant_v)])
    return chemin


# ==============================================================================
# F14 BONUS — TABLEAU DE BORD WEB (délégué au module dédié web.py)
# ==============================================================================

# Re-export pour compatibilité
from web import exporter_dashboard_html, generer_dashboard_html