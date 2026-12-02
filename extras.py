#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
extras.py — Statistiques, graphiques et exportation du bilan.

Fonctionnalités :
    F13 : afficher_statistiques() — total par membre (payé et part due),
          par catégorie (avec %), par mois ; barres COLORÉES dans le terminal.
          tracer_statistiques()   — mêmes statistiques en figure Matplotlib
                                    (3 graphiques + export PNG).
    F14 : generer_bilan_texte()  — synthèse complète (soldes + virements)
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

# Palette (codes couleur 256) : bleu, orange, vert, rose, jaune, violet, cyan, rouge
PALETTE = [39, 208, 41, 205, 220, 141, 45, 203]
GRIS = 240

# Caractères de remplissage fin : de 0/8 à 8/8 d'une cellule
_DEMI_BLOCS = " ▏▎▍▌▋▊▉█"


def _c(texte: str, code: int, gras: bool = False) -> str:
    """Colorie un texte (code couleur 256). Sans effet si les couleurs sont désactivées."""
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
                           largeur_max: int = 24, couleur: int = 39) -> str:
    """Barre pleine précise au 1/8 de cellule, colorée, avec fond gris pour le vide.

    Exemple : ██████████▌░░░░░░░░░░░░░
    """
    if valeur_max <= 0 or valeur <= 0:
        return _c("░" * largeur_max, GRIS)

    huitiemes = min(largeur_max * 8, max(1, (valeur * largeur_max * 8) // valeur_max))
    pleines, reste = divmod(huitiemes, 8)
    remplie = "█" * pleines + (_DEMI_BLOCS[reste] if reste else "")
    vide = "░" * (largeur_max - len(remplie))
    return _c(remplie, couleur) + _c(vide, GRIS)


def _calculer_stats(groupe: Groupe) -> dict:
    """Calcule toutes les statistiques (utilisé par le terminal ET par Matplotlib).

    Retourne un dict avec : total, paye (par membre), du (par membre),
    categories, mois. Tous les montants sont en millimes.
    """
    paye: dict[str, int] = {m.nom: 0 for m in groupe.membres}
    du: dict[str, int] = {m.nom: 0 for m in groupe.membres}

    for d in groupe.depenses:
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
    for d in groupe.depenses:
        categories[d.categorie.strip().capitalize() or "Général"] += d.montant
        mois[d.date[:7]] += d.montant

    return {
        "total": sum(d.montant for d in groupe.depenses),
        "paye": paye,
        "du": du,
        "categories": dict(categories),
        "mois": dict(mois),
    }


def _pct_str(montant: int, total: int) -> str:
    """Pourcentage arrondi au dixième, calculé en entiers."""
    if total <= 0:
        return "0.0%"
    dixieme = (montant * 1000 + total // 2) // total
    return f"{dixieme // 10}.{dixieme % 10}%"


def afficher_statistiques(groupe: Groupe) -> None:
    """F13 : Affiche les statistiques détaillées avec barres colorées.

    Les anciens membres (supprimés après règlement) restent visibles dans
    « par membre » : les statistiques portent sur tout l'historique, donc les
    totaux restent égaux à 100 %.
    """
    if not groupe.depenses:
        print("\nAucune dépense enregistrée. Statistiques indisponibles.")
        return

    s = _calculer_stats(groupe)
    total = s["total"]
    trait = _c("═" * 78, 45)

    print("\n" + trait)
    print("  " + _titre(f"STATISTIQUES — GROUPE : {groupe.nom.upper()}", 220))
    print(trait)
    print(f"  Nombre de dépenses : {_c(str(len(groupe.depenses)), 255, gras=True)}")
    print(f"  Montant total      : {_c(format_montant(total), 41, gras=True)}")

    # --- Par membre : une couleur par membre ---
    print("\n  " + _titre("▌ TOTAL PAR MEMBRE", 39) + _c("  (payé = avancé ; dû = part)", GRIS))
    max_m = max(s["paye"].values(), default=0)
    a_anciens = False
    ordre = sorted(s["paye"].items(), key=lambda x: (-x[1], x[0].casefold()))
    for i, (nom, m) in enumerate(ordre):
        couleur = PALETTE[i % len(PALETTE)]
        du = s["du"].get(nom, 0)
        ancien = trouver_membre(groupe, nom) is None
        a_anciens = a_anciens or ancien
        suffixe = _c("  (ancien membre)", GRIS) if ancien else ""
        print(f"  {_c(f'{nom:<12}', couleur, gras=True)} "
              f"payé {format_montant(m):>12} ({_pct_str(m, total):>6})  "
              f"dû {format_montant(du):>12}  "
              f"{dessiner_barre_coloree(m, max_m, 20, couleur)}{suffixe}")
    if a_anciens:
        print(_c("  Note : les anciens membres retirés après règlement restent affichés "
                 "pour conserver l'intégrité des totaux (100 %).", GRIS))

    # --- Par catégorie ---
    print("\n  " + _titre("▌ TOTAL PAR CATÉGORIE", 208))
    max_c = max(s["categories"].values(), default=0)
    ordre_c = sorted(s["categories"].items(), key=lambda x: (-x[1], x[0].casefold()))
    for i, (cat, m) in enumerate(ordre_c):
        couleur = PALETTE[(i + 1) % len(PALETTE)]
        print(f"  {_c(f'{cat:<15}', couleur, gras=True)} {format_montant(m):>12}  "
              f"({_pct_str(m, total):>6})  {dessiner_barre_coloree(m, max_c, 22, couleur)}")

    # --- Par mois ---
    print("\n  " + _titre("▌ TOTAL PAR MOIS", 45))
    max_mois = max(s["mois"].values(), default=0)
    for mois in sorted(s["mois"]):
        m = s["mois"][mois]
        print(f"  {_c(f'{mois:<15}', 45, gras=True)} {format_montant(m):>12}  "
              f"({_pct_str(m, total):>6})  {dessiner_barre_coloree(m, max_mois, 22, 45)}")

    print(trait)


def tracer_statistiques(groupe: Groupe, chemin: str = "statistiques.png",
                        afficher: bool = True) -> str:
    """F13 (bonus) : trace les statistiques avec Matplotlib (3 graphiques) et exporte un PNG.

    - Par membre : barres groupées « payé » / « dû »
    - Par catégorie : barres horizontales avec pourcentage
    - Par mois : barres verticales
    Retourne le chemin du PNG. Lève ImportError si matplotlib n'est pas installé.
    """
    try:
        import matplotlib
        if not afficher:
            matplotlib.use("Agg")      # pas de fenêtre : on écrit seulement le fichier
        import matplotlib.pyplot as plt
    except ImportError as e:
        raise ImportError(
            "Matplotlib n'est pas installé. Installez-le avec : pip install matplotlib"
        ) from e

    if not groupe.depenses:
        raise ValueError("Aucune dépense enregistrée. Graphiques indisponibles.")

    s = _calculer_stats(groupe)
    total = s["total"]
    tnd = lambda millimes: millimes / 1000          # millimes -> TND pour l'affichage

    fig, (ax1, ax2, ax3) = plt.subplots(1, 3, figsize=(16, 5))
    fig.suptitle(f"Statistiques — {groupe.nom} (total : {format_montant(total)})",
                 fontsize=14, fontweight="bold")

    # 1) Par membre : payé vs dû (barres groupées)
    noms = sorted(s["paye"], key=str.casefold)
    pos = list(range(len(noms)))
    larg = 0.38
    paye = [tnd(s["paye"][n]) for n in noms]
    du = [tnd(s["du"].get(n, 0)) for n in noms]
    b1 = ax1.bar([p - larg / 2 for p in pos], paye, larg, label="Payé", color="#2a9d8f")
    b2 = ax1.bar([p + larg / 2 for p in pos], du, larg, label="Dû", color="#e76f51")
    ax1.bar_label(b1, fmt="%.1f", fontsize=8)
    ax1.bar_label(b2, fmt="%.1f", fontsize=8)
    ax1.set_xticks(pos)
    ax1.set_xticklabels(noms, rotation=30, ha="right")
    ax1.set_ylabel("TND")
    ax1.set_title("Par membre")
    ax1.legend()

    # 2) Par catégorie : barres horizontales + pourcentage
    cats = sorted(s["categories"].items(), key=lambda x: x[1])      # petit -> grand
    valeurs_c = [tnd(m) for _, m in cats]
    couleurs = [plt.cm.tab10(i % 10) for i in range(len(cats))]
    barres = ax2.barh([c for c, _ in cats], valeurs_c, color=couleurs, edgecolor="black")
    ax2.bar_label(barres, labels=[f"{v:.1f}  ({_pct_str(m, total)})"
                                  for v, (_, m) in zip(valeurs_c, cats)], fontsize=8, padding=3)
    ax2.set_xlabel("TND")
    ax2.set_title("Par catégorie")
    ax2.margins(x=0.25)

    # 3) Par mois : barres verticales
    mois = sorted(s["mois"])
    valeurs_m = [tnd(s["mois"][m]) for m in mois]
    b3 = ax3.bar(mois, valeurs_m, color="#457b9d", edgecolor="black")
    ax3.bar_label(b3, fmt="%.1f", fontsize=8)
    ax3.set_ylabel("TND")
    ax3.set_title("Par mois")
    ax3.tick_params(axis="x", rotation=45)

    fig.tight_layout()
    fig.savefig(chemin, dpi=200)
    if afficher:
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

    with open(chemin, "w", newline="", encoding="utf-8-sig") as f:
        writer = csv.writer(f)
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