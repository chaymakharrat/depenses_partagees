#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Configuration des chemins de l'interface terminal."""

import os

# Chemin absolu garanti vers groupe.json (évite tout problème de répertoire de lancement)
REPERTOIRE_COURANT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FICHIER_JSON = os.path.join(REPERTOIRE_COURANT, "groupe.json")
