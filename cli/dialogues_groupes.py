#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Dialogues de gestion des groupes et des membres dans le terminal."""

import os

from cli.config import FICHIER_JSON, REPERTOIRE_COURANT
from noyau import (
    Groupe,
    ajouter_membre,
    charger_groupe,
    creer_groupe,
    est_groupe_vide,
    groupe_existe,
    lister_groupes_disponibles,
    lister_membres,
    nom_fichier_groupe,
    normaliser_nom_groupe,
    sauvegarder_groupe,
    supprimer_groupe,
    supprimer_membre,
)


def dialogue_ajouter_membre(groupe: Groupe) -> None:
    """Dialogue pour ajouter un membre (redemande en cas d'erreur)."""
    print(f"\n  [Groupe : {groupe.nom}]")
    while True:
        nom = input("  Nom du nouveau membre (Entrée pour annuler) : ").strip()
        if not nom:
            print("  Annulé.")
            return
        try:
            nouveau = ajouter_membre(groupe, nom)
            break
        except ValueError as e:
            print(f"  [!] {e}")
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Membre '{nouveau.nom}' ajouté au groupe '{groupe.nom}'.")


def dialogue_supprimer_membre(groupe: Groupe) -> None:
    """Dialogue pour supprimer un membre (redemande en cas d'erreur)."""
    print(f"\n  [Groupe : {groupe.nom}]")
    membres = lister_membres(groupe)
    if not membres:
        print(f"  Aucun membre dans le groupe '{groupe.nom}'.")
        return
    print(f"  Membres actuels : {', '.join(membres)}")
    while True:
        nom = input("  Nom du membre à supprimer (Entrée pour annuler) : ").strip()
        if not nom:
            print("  Annulé.")
            return
        try:
            supprime = supprimer_membre(groupe, nom)
            break
        except ValueError as e:
            print(f"  [!] {e}")
    sauvegarder_groupe(groupe, FICHIER_JSON)
    print(f"  ✔ Membre '{supprime.nom}' supprimé du groupe '{groupe.nom}'.")


def dialogue_creer_groupe(groupe_actuel: Groupe) -> Groupe:
    """Dialogue pour créer un nouveau groupe vide (redemande en cas d'erreur)."""
    dossier_groupes = os.path.join(REPERTOIRE_COURANT, "groupes")
    os.makedirs(dossier_groupes, exist_ok=True)
    sauvegarder_groupe(groupe_actuel, nom_fichier_groupe(groupe_actuel.nom, dossier_groupes))

    while True:
        nom = input("  Nom du nouveau groupe (Entrée pour annuler) : ").strip()
        if not nom:
            print("  Annulé.")
            return groupe_actuel
        try:
            nouveau_groupe = creer_groupe(nom)   # 1re lettre majuscule, le reste en minuscules
            if groupe_existe(nouveau_groupe.nom, dossier_groupes):
                raise ValueError(
                    f"Un groupe nommé '{nouveau_groupe.nom}' existe déjà (la casse est ignorée)."
                )
            break
        except ValueError as e:
            print(f"  [!] {e}")

    sauvegarder_groupe(nouveau_groupe, nom_fichier_groupe(nouveau_groupe.nom, dossier_groupes))
    sauvegarder_groupe(nouveau_groupe, FICHIER_JSON)
    print(f"  ✔ Nouveau groupe '{nouveau_groupe.nom}' créé et actif.")
    return nouveau_groupe


def dialogue_renommer_groupe(groupe: Groupe) -> None:
    """Dialogue pour renommer le groupe actuel (redemande en cas d'erreur)."""
    dossier_groupes = os.path.join(REPERTOIRE_COURANT, "groupes")
    os.makedirs(dossier_groupes, exist_ok=True)
    ancien_fichier = nom_fichier_groupe(groupe.nom, dossier_groupes)

    while True:
        saisie = input(f"  Nouveau nom pour '{groupe.nom}' (Entrée pour annuler) : ").strip()
        if not saisie:
            print("  Annulé.")
            return
        try:
            nom = normaliser_nom_groupe(saisie)
            if groupe_existe(nom, dossier_groupes, ignorer=groupe.nom):
                raise ValueError(f"Un groupe nommé '{nom}' existe déjà (la casse est ignorée).")
            break
        except ValueError as e:
            print(f"  [!] {e}")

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

    while True:
        rep = input("\n  Numéro du groupe à ouvrir (Entrée pour annuler) : ").strip()
        if not rep:
            return groupe_actuel
        if rep.isdigit() and 1 <= int(rep) <= len(dispos):
            _, chemin_choisi = dispos[int(rep) - 1]
            nouveau = charger_groupe(chemin_choisi)
            sauvegarder_groupe(nouveau, FICHIER_JSON)
            print(f"  ✔ Groupe actif basculé sur : '{nouveau.nom}' "
                  f"({len(nouveau.membres)} membres, {len(nouveau.depenses)} dépenses).")
            return nouveau
        print(f"  [!] Numéro invalide : choisissez entre 1 et {len(dispos)}.")


def dialogue_supprimer_groupe(groupe_actuel: Groupe) -> Groupe:
    """Supprime un groupe enregistré uniquement s'il est vide (0 membre, 0 dépense)."""
    #crer le path du dossier groupes
    dossier_groupes = os.path.join(REPERTOIRE_COURANT, "groupes")
    os.makedirs(dossier_groupes, exist_ok=True)
    #C’est utile si vous supprimez un autre groupe ou si vous annulez la suppression, pour que le groupe actif soit sauvegardé avant de continuer.
    sauvegarder_groupe(groupe_actuel, nom_fichier_groupe(groupe_actuel.nom, dossier_groupes))
    sauvegarder_groupe(groupe_actuel, FICHIER_JSON)

    dispos = lister_groupes_disponibles(dossier_groupes)
    if len(dispos) <= 1:
        print("  Impossible de supprimer le seul groupe existant "
              "(créez d'abord un autre groupe ou renommez-le).")
        return groupe_actuel

    print("\n  Groupes enregistrés :")
    for i, (nom_g, chemin) in enumerate(dispos, 1):
        g_info = charger_groupe(chemin)
        etat = "(vide)" if est_groupe_vide(g_info) else f"({len(g_info.membres)} membre(s), {len(g_info.depenses)} dépense(s))"
        actif = " (actuellement ouvert)" if nom_g.casefold() == groupe_actuel.nom.casefold() else ""
        print(f"   {i}. {nom_g:<18} {etat}{actif}")

    while True:
        rep = input("\n  Numéro du groupe vide à supprimer (Entrée pour annuler) : ").strip()
        if not rep:
            print("  Annulé.")
            return groupe_actuel
        if not (rep.isdigit() and 1 <= int(rep) <= len(dispos)):
            print(f"  [!] Numéro invalide : choisissez entre 1 et {len(dispos)}.")
            continue

        nom_choisi, chemin_choisi = dispos[int(rep) - 1]
        g_choisi = charger_groupe(chemin_choisi)
        if not est_groupe_vide(g_choisi):
            print(f"  [!] Impossible de supprimer '{g_choisi.nom}' : il n'est pas vide "
                  f"({len(g_choisi.membres)} membre(s), {len(g_choisi.depenses)} dépense(s)).")
            #passe directement au début de la boucle while, sans exécuter le reste du tour actuel
            continue

        conf = input(f"  Confirmer la suppression définitive du groupe vide '{nom_choisi}' ? (o/N) : ").strip().lower()
        if conf not in ("o", "oui"):
            print("  Annulé.")
            return groupe_actuel

        nom_supprime = supprimer_groupe(nom_choisi, dossier_groupes)
        if nom_supprime.casefold() == groupe_actuel.nom.casefold():
            restants = lister_groupes_disponibles(dossier_groupes)
            #ignore 
            _, chemin_suivant = restants[0]
            nouveau = charger_groupe(chemin_suivant)
            sauvegarder_groupe(nouveau, FICHIER_JSON)
            print(f"  ✔ Groupe vide '{nom_supprime}' supprimé. Groupe actif basculé sur : '{nouveau.nom}'.")
            return nouveau

        print(f"  ✔ Groupe vide '{nom_supprime}' supprimé.")
        return groupe_actuel
