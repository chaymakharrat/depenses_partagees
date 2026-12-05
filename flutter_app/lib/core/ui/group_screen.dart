import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../services/export_service.dart';
import '../services/montant_utils.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'common.dart';

class GroupScreen extends StatelessWidget {
  final AppState state;
  final VoidCallback? onSupprimerGroupe;
  const GroupScreen({super.key, required this.state, this.onSupprimerGroupe});

  Future<void> _renommer(BuildContext context) async {
    final nom = await saisirTexte(context,
        titre: 'Renommer le groupe', initial: state.groupe.nom, label: 'Nom du groupe');
    if (nom == null || !context.mounted) return;
    final err = state.renommer(nom);
    if (err != null) toast(context, err, erreur: true);
  }

  Future<void> _ajouterMembre(BuildContext context) async {
    final nom = await saisirTexte(context, titre: 'Nouveau membre', label: 'Prénom');
    if (nom == null || !context.mounted) return;
    final err = state.ajouterMembre(nom);
    if (err != null) toast(context, err, erreur: true);
  }

  Future<void> _supprimerMembre(BuildContext context, String nom) async {
    final ok = await confirmer(context, 'Retirer $nom ?', '$nom sera retiré du groupe.',
        action: 'Retirer');
    if (!ok || !context.mounted) return;
    final err = state.supprimerMembre(nom);
    if (err != null) toast(context, err, erreur: true);
  }

  /// Export réel en fichier .txt / .csv (exigé par l'énoncé), partagé via la feuille système.
  Future<void> _exporter(BuildContext context, String contenu, String extension) async {
    try {
      final base = state.groupe.nom.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
      final dir = await getTemporaryDirectory();
      final fichier = File('${dir.path}/bilan_$base.$extension');
      await fichier.writeAsString(contenu);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(fichier.path)], subject: 'Bilan de règlement — ${state.groupe.nom}'),
      );
    } catch (e) {
      if (context.mounted) toast(context, "Export impossible : $e", erreur: true);
    }
  }

  Widget _stat(IconData icon, String valeur, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(valeur,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          Text(label, style: TextStyle(color: Colors.white.withAlpha(204), fontSize: 12)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = state.groupe;
    final cs = Theme.of(context).colorScheme;
    final pc = context.pc;
    final total = g.depenses.fold<int>(0, (a, d) => a + d.montant);
    final nonSoldees = g.depenses.where((d) => !d.soldee).length;
    final sombre = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            PartageLogo(size: 32),
            SizedBox(width: 10),
            PartageWordmark(),
          ],
        ),
        actions: [
          IconButton(
            tooltip: sombre ? 'Mode clair' : 'Mode sombre',
            icon: Icon(sombre ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
            onPressed: () =>
                themeModeNotifier.value = sombre ? ThemeMode.light : ThemeMode.dark,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // Carte plate bleu marine (sans dégradé), comme « Qui paie qui » du HTML.
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: pc.planBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(g.nom,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    IconButton(
                      tooltip: 'Renommer',
                      onPressed: () => _renommer(context),
                      icon: const Icon(Icons.edit_rounded, color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _stat(Icons.payments_rounded, MontantUtils.formatMontant(total), 'Total'),
                    _stat(Icons.receipt_long_rounded, '${g.depenses.length}', 'Dépenses'),
                    _stat(Icons.pending_actions_rounded, '$nonSoldees', 'À régler'),
                    _stat(Icons.groups_rounded, '${g.membres.length}', 'Membres'),
                  ],
                ),
              ],
            ),
          ),
          const SectionTitle('Membres'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final m in g.membres)
                InputChip(
                  avatar: MembreAvatar(nom: m.nom, rayon: 12),
                  label: Text(m.nom),
                  onDeleted: () => _supprimerMembre(context, m.nom),
                ),
              ActionChip(
                avatar: Icon(Icons.person_add_rounded, size: 18, color: pc.emerald),
                label: const Text('Ajouter'),
                onPressed: () => _ajouterMembre(context),
              ),
            ],
          ),
          const SectionTitle('Exporter le bilan'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.description_rounded),
                  title: const Text('Exporter en TXT'),
                  subtitle: const Text('Fichier .txt à partager ou enregistrer'),
                  onTap: () => _exporter(context, ExportService.genererBilanTexte(g), 'txt'),
                ),
                Divider(color: cs.outline, height: 1),
                ListTile(
                  leading: const Icon(Icons.table_chart_rounded),
                  title: const Text('Exporter en CSV'),
                  subtitle: const Text('Ouverture directe dans Excel (UTF-8, « ; »)'),
                  onTap: () => _exporter(context, ExportService.genererBilanCsv(g), 'csv'),
                ),
              ],
            ),
          ),
          const SectionTitle('Données'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.cleaning_services_rounded),
                  title: const Text('Vider ce groupe'),
                  subtitle: const Text('Supprime membres, dépenses et remboursements'),
                  onTap: () async {
                    final ok = await confirmer(context, 'Vider le groupe ?',
                        'Membres, dépenses et remboursements seront supprimés.',
                        action: 'Vider');
                    if (ok) state.vider();
                  },
                ),
                Divider(color: cs.outline, height: 1),
                ListTile(
                  leading: Icon(Icons.delete_forever_rounded, color: cs.error),
                  title: const Text('Supprimer ce groupe'),
                  onTap: () async {
                    final ok = await confirmer(context, 'Supprimer « ${g.nom} » ?',
                        'Le groupe disparaîtra de la liste.', action: 'Supprimer');
                    if (ok) onSupprimerGroupe?.call();
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}