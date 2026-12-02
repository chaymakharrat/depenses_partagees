#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
api.py — Serveur API REST (FastAPI) pour l'application Dépenses Partagées.

Permet de connecter une application mobile (ex: Flutter / Android / iOS) ou une
application Web au même moteur métier (noyau.py) et aux mêmes fichiers JSON
que le terminal (main.py).

Lancement :
    python api.py
    # ou : uvicorn api:app --reload --host 0.0.0.0 --port 8000

Documentation interactive automatique :
    http://localhost:8000/docs  (Swagger UI pour tester toutes les routes en un clic)
    http://localhost:8000/redoc (ReDoc)
"""

import os
from typing import Optional
from fastapi import FastAPI, HTTPException, Query, status
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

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
    regler,
    repartir_depense,
    sauvegarder_groupe,
    supprimer_depense,
    supprimer_groupe,
    supprimer_membre,
    trier_depenses,
    trouver_membre,
    verifier_soldes,
)

# Chemins absolus
REPERTOIRE_COURANT = os.path.dirname(os.path.abspath(__file__))
FICHIER_ACTIF_JSON = os.path.join(REPERTOIRE_COURANT, "groupe.json")
DOSSIER_GROUPES = os.path.join(REPERTOIRE_COURANT, "groupes")
os.makedirs(DOSSIER_GROUPES, exist_ok=True)

# Application FastAPI
app = FastAPI(
    title="Dépenses Partagées — API Mobile & Web",
    description="Backend REST connecté au moteur Python (noyau.py). Compatible Flutter, Web et Terminal.",
    version="1.0.0",
)

# Configuration CORS (permet à Flutter Web et mobile d'appeler l'API sans blocage)
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


# ==============================================================================
# MODÈLES PYDANTIC (Schémas de validation des requêtes)
# ==============================================================================

class NouveauGroupeReq(BaseModel):
    nom: str = Field(..., min_length=1, description="Nom du nouveau groupe (ex: Colocation, Voyage)")


class RenommerGroupeReq(BaseModel):
    nouveau_nom: str = Field(..., min_length=1, description="Nouveau nom pour le groupe")


class MembreReq(BaseModel):
    nom: str = Field(..., min_length=1, description="Nom du membre (ex: Ali, Sara)")


class DepenseReq(BaseModel):
    date: Optional[str] = Field(None, description="Date au format AAAA-MM-JJ (défaut : aujourd'hui)")
    montant: str = Field(..., description="Montant en TND (ex: '12.500', '12.5', '12,500')")
    payeur: str = Field(..., min_length=1, description="Nom du membre ayant payé")
    beneficiaires: Optional[list[str]] = Field(None, description="Liste des bénéficiaires (défaut : tous)")
    categorie: Optional[str] = Field("Général", description="Catégorie (ex: Courses, Restaurant, Loyer)")
    description: Optional[str] = Field("", description="Description libre")


class ModifierDepenseReq(BaseModel):
    date: Optional[str] = None
    montant: Optional[str] = None
    payeur: Optional[str] = None
    beneficiaires: Optional[list[str]] = None
    categorie: Optional[str] = None
    description: Optional[str] = None


# ==============================================================================
# HELPERS DE GESTION DES FICHIERS
# ==============================================================================

def get_chemin_groupe(nom_groupe: str) -> str:
    """Trouve le chemin du fichier JSON pour un nom de groupe donné."""
    if nom_groupe.lower() == "actif":
        if os.path.exists(FICHIER_ACTIF_JSON):
            return FICHIER_ACTIF_JSON
        # Si groupe.json n'existe pas, on cherche le premier dans groupes/
        dispos = lister_groupes_disponibles(DOSSIER_GROUPES)
        if dispos:
            return dispos[0][1]
        raise HTTPException(status_code=404, detail="Aucun groupe actif disponible.")

    # Chercher par nom exact ou insensible à la casse dans DOSSIER_GROUPES
    dispos = lister_groupes_disponibles(DOSSIER_GROUPES)
    for n, p in dispos:
        if n.casefold() == nom_groupe.casefold():
            return p

    # Fichier direct
    chemin = nom_fichier_groupe(nom_groupe, DOSSIER_GROUPES)
    if os.path.exists(chemin):
        return chemin

    raise HTTPException(status_code=404, detail=f"Groupe '{nom_groupe}' introuvable.")


def sauver_groupe_auto(groupe: Groupe) -> None:
    """Sauvegarde le groupe dans son fichier et synchronise groupe.json si actif."""
    chemin = nom_fichier_groupe(groupe.nom, DOSSIER_GROUPES)
    sauvegarder_groupe(groupe, chemin)

    # Si c'est aussi le groupe actif à la racine, on le synchronise
    if os.path.exists(FICHIER_ACTIF_JSON):
        try:
            g_actif = charger_groupe(FICHIER_ACTIF_JSON)
            if g_actif.nom.casefold() == groupe.nom.casefold():
                sauvegarder_groupe(groupe, FICHIER_ACTIF_JSON)
        except Exception:
            pass


def serialiser_groupe(groupe: Groupe) -> dict:
    """Convertit un Groupe en dictionnaire JSON prêt pour Flutter."""
    soldes = calculer_soldes(groupe)
    equilibre = verifier_soldes(soldes)
    virements = regler(soldes)
    total_general = sum(d.montant for d in groupe.depenses)
    non_soldees = sum(1 for d in groupe.depenses if not d.soldee)

    return {
        "nom": groupe.nom,
        "membres": [m.nom for m in groupe.membres],
        "total_depenses": len(groupe.depenses),
        "total_montant_millimes": total_general,
        "total_montant_formate": format_montant(total_general),
        "nb_non_soldees": non_soldees,
        "equilibre": equilibre,
        "nb_virements_necessaires": len(virements),
        "depenses": [
            {
                "id": d.id,
                "date": d.date,
                "montant_millimes": d.montant,
                "montant_formate": format_montant(d.montant),
                "payeur": d.payeur.nom,
                "beneficiaires": [b.nom for b in d.beneficiaires],
                "categorie": d.categorie,
                "description": d.description,
                "soldee": d.soldee,
            }
            for d in groupe.depenses
        ],
    }


# ==============================================================================
# ROUTES : GROUPES
# ==============================================================================

@app.get("/", summary="Page d'accueil de l'API")
def root():
    return {
        "application": "Dépenses Partagées — API REST",
        "documentation": "/docs",
        "statut": "en ligne",
    }


@app.get("/groupes", summary="Lister tous les groupes enregistrés")
def route_lister_groupes():
    dispos = lister_groupes_disponibles(DOSSIER_GROUPES)
    groupe_actif_nom = ""
    if os.path.exists(FICHIER_ACTIF_JSON):
        try:
            groupe_actif_nom = charger_groupe(FICHIER_ACTIF_JSON).nom
        except Exception:
            pass

    resultat = []
    for nom_g, chemin in dispos:
        try:
            g = charger_groupe(chemin)
            resultat.append({
                "nom": g.nom,
                "nb_membres": len(g.membres),
                "nb_depenses": len(g.depenses),
                "total_formate": format_montant(sum(d.montant for d in g.depenses)),
                "est_actif": g.nom.casefold() == groupe_actif_nom.casefold(),
            })
        except Exception:
            continue
    return resultat


@app.get("/groupes/{nom_groupe}", summary="Consulter un groupe spécifique")
def route_obtenir_groupe(nom_groupe: str):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    return serialiser_groupe(groupe)


@app.post("/groupes", status_code=status.HTTP_201_CREATED, summary="Créer un nouveau groupe")
def route_creer_groupe(data: NouveauGroupeReq):
    try:
        g = creer_groupe(data.nom)
        sauver_groupe_auto(g)
        return {"message": f"Groupe '{g.nom}' créé avec succès.", "groupe": serialiser_groupe(g)}
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))


@app.post("/groupes/{nom_groupe}/activer", summary="Définir comme groupe actif du terminal")
def route_activer_groupe(nom_groupe: str):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    sauvegarder_groupe(groupe, FICHIER_ACTIF_JSON)
    return {"message": f"Le groupe '{groupe.nom}' est désormais le groupe actif."}


@app.put("/groupes/{nom_groupe}", summary="Renommer un groupe")
def route_renommer_groupe(nom_groupe: str, data: RenommerGroupeReq):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    ancien_nom = groupe.nom
    nouveau_nom = data.nouveau_nom.strip()
    if not nouveau_nom:
        raise HTTPException(status_code=400, detail="Le nouveau nom ne peut pas être vide.")

    groupe.nom = nouveau_nom
    nouveau_chemin = nom_fichier_groupe(nouveau_nom, DOSSIER_GROUPES)
    sauvegarder_groupe(groupe, nouveau_chemin)

    if os.path.exists(chemin) and chemin != nouveau_chemin:
        try:
            os.remove(chemin)
        except OSError:
            pass

    # Synchroniser groupe.json si actif
    if os.path.exists(FICHIER_ACTIF_JSON):
        try:
            g_act = charger_groupe(FICHIER_ACTIF_JSON)
            if g_act.nom.casefold() == ancien_nom.casefold():
                sauvegarder_groupe(groupe, FICHIER_ACTIF_JSON)
        except Exception:
            pass

    return {"message": f"Groupe renommé en '{nouveau_nom}'.", "groupe": serialiser_groupe(groupe)}


@app.delete("/groupes/{nom_groupe}", summary="Supprimer un groupe (seulement s'il est vide)")
def route_supprimer_groupe(nom_groupe: str):
    try:
        nom_supprime = supprimer_groupe(nom_groupe, DOSSIER_GROUPES)
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))

    # Si le groupe supprimé était le groupe actif à la racine, basculer sur un autre
    if os.path.exists(FICHIER_ACTIF_JSON):
        try:
            g_act = charger_groupe(FICHIER_ACTIF_JSON)
            if g_act.nom.casefold() == nom_supprime.casefold():
                restants = lister_groupes_disponibles(DOSSIER_GROUPES)
                if restants:
                    sauvegarder_groupe(charger_groupe(restants[0][1]), FICHIER_ACTIF_JSON)
        except Exception:
            pass

    return {"message": f"Groupe vide '{nom_supprime}' supprimé."}


# ==============================================================================
# ROUTES : MEMBRES
# ==============================================================================

@app.get("/groupes/{nom_groupe}/membres", summary="Lister les membres d'un groupe")
def route_lister_membres(nom_groupe: str):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    soldes = calculer_soldes(groupe)
    return [
        {
            "nom": m,
            "solde_millimes": soldes.get(m, 0),
            "solde_formate": format_montant(soldes.get(m, 0)),
        }
        for m in lister_membres(groupe)
    ]


@app.post("/groupes/{nom_groupe}/membres", status_code=status.HTTP_201_CREATED, summary="Ajouter un membre")
def route_ajouter_membre(nom_groupe: str, data: MembreReq):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    try:
        nouveau = ajouter_membre(groupe, data.nom)
        sauver_groupe_auto(groupe)
        return {"message": f"Membre '{nouveau.nom}' ajouté.", "nom": nouveau.nom}
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))


@app.delete("/groupes/{nom_groupe}/membres/{nom_membre}", summary="Supprimer un membre")
def route_supprimer_membre(nom_groupe: str, nom_membre: str):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    try:
        supprime = supprimer_membre(groupe, nom_membre)
        sauver_groupe_auto(groupe)
        return {"message": f"Membre '{supprime.nom}' supprimé."}
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))


# ==============================================================================
# ROUTES : DÉPENSES
# ==============================================================================

@app.get("/groupes/{nom_groupe}/depenses", summary="Lister et filtrer les dépenses")
def route_lister_depenses(
    nom_groupe: str,
    categorie: Optional[str] = Query(None, description="Filtrer par catégorie"),
    membre: Optional[str] = Query(None, description="Filtrer par membre (payeur ou bénéficiaire)"),
    date_debut: Optional[str] = Query(None, description="Date début AAAA-MM-JJ"),
    date_fin: Optional[str] = Query(None, description="Date fin AAAA-MM-JJ"),
    tri: Optional[str] = Query("date_desc", description="Tri: date_desc, date_asc, montant_desc, montant_asc"),
):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)

    filtre_fn = creer_filtre(categorie=categorie, membre=membre, date_debut=date_debut, date_fin=date_fin)
    depenses_filtrees = filtrer_depenses(groupe.depenses, filtre_fn)

    cle, decroissant = "date", True
    if tri == "date_asc": cle, decroissant = "date", False
    elif tri == "montant_desc": cle, decroissant = "montant", True
    elif tri == "montant_asc": cle, decroissant = "montant", False

    depenses_triees = trier_depenses(depenses_filtrees, cle=cle, decroissant=decroissant)

    return [
        {
            "id": d.id,
            "date": d.date,
            "montant_millimes": d.montant,
            "montant_formate": format_montant(d.montant),
            "payeur": d.payeur.nom,
            "beneficiaires": [b.nom for b in d.beneficiaires],
            "categorie": d.categorie,
            "description": d.description,
            "soldee": d.soldee,
        }
        for d in depenses_triees
    ]


@app.post("/groupes/{nom_groupe}/depenses", status_code=status.HTTP_201_CREATED, summary="Ajouter une dépense")
def route_ajouter_depense(nom_groupe: str, data: DepenseReq):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    try:
        d = ajouter_depense(
            groupe=groupe,
            date_str=data.date,
            montant_str=data.montant,
            payeur_nom=data.payeur,
            beneficiaires_noms=data.beneficiaires,
            categorie=data.categorie or "Général",
            description=data.description or "",
        )
        sauver_groupe_auto(groupe)
        return {
            "message": f"Dépense #{d.id} enregistrée.",
            "depense": {
                "id": d.id,
                "date": d.date,
                "montant_formate": format_montant(d.montant),
                "payeur": d.payeur.nom,
                "beneficiaires": [b.nom for b in d.beneficiaires],
            },
        }
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))


@app.put("/groupes/{nom_groupe}/depenses/{depense_id}", summary="Modifier une dépense")
def route_modifier_depense(nom_groupe: str, depense_id: int, data: ModifierDepenseReq):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    try:
        d = modifier_depense(
            groupe=groupe,
            id_depense=depense_id,
            date_str=data.date,
            montant_str=data.montant,
            payeur_nom=data.payeur,
            beneficiaires_noms=data.beneficiaires,
            categorie=data.categorie,
            description=data.description,
        )
        sauver_groupe_auto(groupe)
        return {"message": f"Dépense #{d.id} modifiée.", "depense_id": d.id}
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))


@app.delete("/groupes/{nom_groupe}/depenses/{depense_id}", summary="Supprimer une dépense")
def route_supprimer_depense(nom_groupe: str, depense_id: int):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    try:
        d = supprimer_depense(groupe, depense_id)
        sauver_groupe_auto(groupe)
        return {"message": f"Dépense #{d.id} supprimée."}
    except ValueError as e:
        raise HTTPException(status_code=400, detail=str(e))


# ==============================================================================
# ROUTES : BILAN, RÈGLEMENT & STATISTIQUES
# ==============================================================================

@app.get("/groupes/{nom_groupe}/bilan", summary="Consulter le bilan et les virements suggérés")
def route_consulter_bilan(nom_groupe: str):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)

    soldes = calculer_soldes(groupe)
    equilibre = verifier_soldes(soldes)
    virements = regler(soldes)
    nb_non_soldees = sum(1 for d in groupe.depenses if not d.soldee)

    return {
        "groupe": groupe.nom,
        "equilibre": equilibre,
        "nb_depenses_non_soldees": nb_non_soldees,
        "soldes": [
            {
                "membre": nom,
                "solde_millimes": solde,
                "solde_formate": format_montant(solde),
                "statut": "crediteur" if solde > 0 else ("debiteur" if solde < 0 else "equilibre"),
            }
            for nom, solde in sorted(soldes.items(), key=lambda x: -x[1])
        ],
        "virements": [
            {
                "debiteur": debiteur,
                "crediteur": crediteur,
                "montant_millimes": montant,
                "montant_formate": format_montant(montant),
            }
            for debiteur, crediteur, montant in virements
        ],
    }


@app.post("/groupes/{nom_groupe}/regler", summary="Marquer toutes les dépenses comme réglées/soldées")
def route_marquer_soldees(nom_groupe: str):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    nb = sum(1 for d in groupe.depenses if not d.soldee)
    if nb == 0:
        return {"message": "Aucune dépense non soldée.", "modifiees": 0}

    marquer_soldees(groupe)
    sauver_groupe_auto(groupe)
    return {"message": f"{nb} dépense(s) marquée(s) comme soldées. Soldes remis à 0.", "modifiees": nb}


@app.get("/groupes/{nom_groupe}/statistiques", summary="Statistiques détaillées par membre, catégorie et mois")
def route_statistiques(nom_groupe: str):
    chemin = get_chemin_groupe(nom_groupe)
    groupe = charger_groupe(chemin)
    total_general = sum(d.montant for d in groupe.depenses)

    # Par membre
    paye_membre = {m.nom: 0 for m in groupe.membres}
    du_membre = {m.nom: 0 for m in groupe.membres}
    for d in groupe.depenses:
        m_p = trouver_membre(groupe, d.payeur)
        nom_p = m_p.nom if m_p else d.payeur.nom
        paye_membre[nom_p] = paye_membre.get(nom_p, 0) + d.montant
        for nom_b, part in repartir_depense(d.montant, d.beneficiaires).items():
            m_b = trouver_membre(groupe, nom_b)
            nom_c = m_b.nom if m_b else nom_b
            du_membre[nom_c] = du_membre.get(nom_c, 0) + part

    # Par catégorie
    par_cat = {}
    for d in groupe.depenses:
        cat = d.categorie.strip().capitalize() or "Général"
        par_cat[cat] = par_cat.get(cat, 0) + d.montant

    # Par mois
    par_mois = {}
    for d in groupe.depenses:
        mois = d.date[:7]
        par_mois[mois] = par_mois.get(mois, 0) + d.montant

    return {
        "groupe": groupe.nom,
        "total_depense_formate": format_montant(total_general),
        "membres": [
            {
                "nom": nom,
                "paye_formate": format_montant(paye_membre.get(nom, 0)),
                "du_formate": format_montant(du_membre.get(nom, 0)),
            }
            for nom in paye_membre
        ],
        "categories": [
            {"categorie": c, "total_millimes": m, "total_formate": format_montant(m)}
            for c, m in sorted(par_cat.items(), key=lambda x: -x[1])
        ],
        "mois": [
            {"mois": m, "total_millimes": v, "total_formate": format_montant(v)}
            for m, v in sorted(par_mois.items())
        ],
    }


# ==============================================================================
# POINT D'ENTRÉE POUR LANCER LE SERVEUR
# ==============================================================================

if __name__ == "__main__":
    import uvicorn
    print("\n" + "=" * 62)
    print("  SERVEUR API DÉPENSES PARTAGÉES (FastAPI)")
    print("=" * 62)
    print("  ✔ Documentation interactive Swagger : http://localhost:8000/docs")
    print("  ✔ Documentation alternative ReDoc    : http://localhost:8000/redoc")
    print("  ✔ Accès depuis mobile (même Wi-Fi)   : http://<VOTRE_IP_LOCALE>:8000/docs")
    print("=" * 62 + "\n")
    uvicorn.run("api:app", host="0.0.0.0", port=8000, reload=True)
