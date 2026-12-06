from contextlib import redirect_stdout
from io import StringIO
import unittest
from unittest.mock import patch

from cli.dialogues_depenses import dialogue_lister_depenses
from noyau import ajouter_depense, ajouter_membre, creer_groupe


class DialogueDepensesTests(unittest.TestCase):
    def test_option_8_redemande_dates_et_tri_invalides(self):
        groupe = creer_groupe("Test filtre")
        ajouter_membre(groupe, "Ali")
        ajouter_depense(groupe, "2026-11-01", 10000, "Ali", ["Ali"])
        saisies = [
            "invalide",
            "2026-11-10",
            "2026-11-01",
            "2026-11-01",
            "2026-11-10",
            "invalide",
            "4",
        ]
        sortie = StringIO()

        with patch("cli.dialogues_depenses._redemander", side_effect=[None, None]), \
                patch("builtins.input", side_effect=saisies) as saisir, \
                redirect_stdout(sortie):
            dialogue_lister_depenses(groupe)

        self.assertEqual(saisir.call_count, len(saisies))
        self.assertIn("Format attendu : AAAA-MM-JJ", sortie.getvalue())
        self.assertIn("La date de début doit être avant la date de fin", sortie.getvalue())
        self.assertIn("Choix invalide : entrez un numéro de 1 à 4", sortie.getvalue())


if __name__ == "__main__":
    unittest.main()
