#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
main.py — Point d'entrée et menu interactif de l'application Dépenses Partagées.

Structure du projet :
    noyau.py                  → Classes de données + toute la logique métier
    extras.py                 → Statistiques, graphiques en barres, export CSV/TXT
    web.py                    → Tableau de bord Web interactif (dashboard.html)
    api.py                    → Serveur API REST (FastAPI) pour mobile Flutter
    cli/config.py             → Chemins absolus de sauvegarde
    cli/saisies.py            → Affichage tabulaire et assistants de saisie
    cli/dialogues_groupes.py  → Dialogues groupes et membres
    cli/dialogues_depenses.py → Dialogues dépenses, règlement et export
    test_noyau.py             → Suite de tests unitaires (14 tests)
    main.py                   → Menu principal et boucle d'exécution (ce fichier)

Lancement :
    python main.py            → démarre l'application
    python test_noyau.py      → lance les tests
"""

import os

from cli.config import FICHIER_JSON, REPERTOIRE_COURANT
from cli.dialogues_depenses import (
    dialogue_ajouter_depense,
    dialogue_exporter,
    dialogue_lister_depenses,
    dialogue_marquer_soldees,
    dialogue_modifier_depense,
    dialogue_supprimer_depense,
)
from cli.dialogues_groupes import (
    dialogue_ajouter_membre,
    dialogue_changer_groupe,
    dialogue_creer_groupe,
    dialogue_renommer_groupe,
    dialogue_supprimer_groupe,
    dialogue_supprimer_membre,
)
from cli.saisies import afficher_tableau_depenses  # réexporté pour compatibilité
from extras import (
    afficher_bilan,
    afficher_statistiques,
    tracer_statistiques,
)
from noyau import (
    Groupe,
    calculer_soldes,
    charger_groupe,
    creer_groupe,
    format_montant,
    lister_membres,
    nom_fichier_groupe,
    sauvegarder_groupe,
    verifier_soldes,
)
from web import exporter_dashboard_html


# ==============================================================================
# MENU PRINCIPAL
# ==============================================================================

def afficher_menu(groupe: Groupe) -> None:
    """Affiche le menu principal avec toutes les fonctionnalités du projet."""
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
    print("   4. Supprimer un groupe (si vide)")
    print("  MEMBRES")
    print("   5. Lister les membres")
    print("   6. Ajouter un membre")
    print("   7. Supprimer un membre")
    print("  DÉPENSES")
    print("   8. Lister / filtrer / trier les dépenses")
    print("   9. Ajouter une dépense")
    print("  10. Modifier une dépense")
    print("  11. Supprimer une dépense")
    print("  BILAN & RÈGLEMENT")
    print("  12. Consulter soldes et plan de règlement")
    print("  13. Statistiques et graphiques textuels")
    print("  14. Marquer les dépenses comme réglées (soldées)")
    print("  EXPORT & WEB")
    print("  15. Exporter le bilan (CSV / TXT)")
    print("  16. Ouvrir le tableau de bord Web (dashboard.html)")
    print("  17. Lancer la suite de tests unitaires")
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
            choix = input("  Votre choix (0–17) : ").strip()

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
                groupe = dialogue_supprimer_groupe(groupe)

            elif choix == "5":
                membres = lister_membres(groupe)
                if membres:
                    soldes = calculer_soldes(groupe)
                    print(f"\n  Membres du groupe '{groupe.nom}' ({len(membres)}) :")
                    for i, m in enumerate(membres, 1):
                        print(f"    {i}. {m:<15} ({format_montant(soldes.get(m, 0))})")
                else:
                    print("  Aucun membre dans ce groupe.")

            elif choix == "6":
                dialogue_ajouter_membre(groupe)

            elif choix == "7":
                dialogue_supprimer_membre(groupe)

            elif choix == "8":
                dialogue_lister_depenses(groupe)

            elif choix == "9":
                dialogue_ajouter_depense(groupe)

            elif choix == "10":
                dialogue_modifier_depense(groupe)

            elif choix == "11":
                dialogue_supprimer_depense(groupe)

            elif choix == "12":
                afficher_bilan(groupe)

            elif choix == "13":
                afficher_statistiques(groupe)
                rep = input("\n  Afficher aussi les graphitlib ? (o/N) : ").strip().lower()
                if rep in ("o", "oui"):
                    try:
                        chemin = tracer_statistiques(groupe, "statistiques.png")
                        print(f"  ✔ Graphiques enregistrés dans '{chemin}'.")
                    except (ImportError, ValueError) as e:
                        print(f"  [!] {e}")

            elif choix == "14":
                dialogue_marquer_soldees(groupe)

            elif choix == "15":
                dialogue_exporter(groupe)

            elif choix == "16":
                exporter_dashboard_html(groupe, "dashboard.html", ouvrir=True)
                print("  ✔ Tableau de bord Web généré et ouvert dans votre navigateur !")

            elif choix == "17":
                from test_noyau import lancer_tous_les_tests
                lancer_tous_les_tests()

            else:
                print("  Choix invalide. Entrez un numéro entre 0 et 17.")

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
