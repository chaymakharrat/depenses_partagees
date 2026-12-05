import 'package:flutter/material.dart';
import '../services/bilan_service.dart';
import '../services/montant_utils.dart';
import '../state/app_state.dart';
import '../state/groupes_state.dart';
import 'app_theme.dart';
import 'common.dart';
import 'home_screen.dart';

class GroupesListScreen extends StatelessWidget {
  final GroupesState groupes;
  const GroupesListScreen({super.key, required this.groupes});

  void _ouvrir(BuildContext context, AppState s) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => HomeScreen(
        state: s,
        onSupprimerGroupe: () {
          groupes.supprimer(s.id);
          Navigator.of(context).pop(); // retour à la liste
        },
      ),
    ));
  }

  Future<void> _creer(BuildContext context) async {
    final nom = await saisirTexte(context, titre: 'Nouveau groupe', label: 'Nom du groupe');
    if (nom == null || !context.mounted) return;
    final r = groupes.creer(nom);
    if (r.erreur != null) {
      toast(context, r.erreur!, erreur: true);
      return;
    }
    _ouvrir(context, r.groupe!);
  }

  Future<void> _renommer(BuildContext context, AppState s) async {
    final nom = await saisirTexte(context,
        titre: 'Renommer le groupe', initial: s.groupe.nom, label: 'Nom du groupe');
    if (nom == null || !context.mounted) return;
    final err = s.renommer(nom);
    if (err != null) toast(context, err, erreur: true);
  }

  Future<void> _supprimer(BuildContext context, AppState s) async {
    final ok = await confirmer(context, 'Supprimer « ${s.groupe.nom} » ?',
        'Les membres, dépenses et remboursements seront perdus.',
        action: 'Supprimer');
    if (ok) groupes.supprimer(s.id);
  }

  Widget _carte(BuildContext context, AppState s) {
    final g = s.groupe;
    final pc = context.pc;
    final total = g.depenses.fold<int>(0, (a, d) => a + d.montant);
    final nbVirements = BilanService.regler(s.soldes).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () => _ouvrir(context, s),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: couleurMembre(g.nom),
              child: const Icon(Icons.groups_rounded, color: Colors.white),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(g.nom,
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(
                    '${g.membres.length} membre(s) · ${g.depenses.length} dépense(s) · '
                    '${MontantUtils.formatMontant(total)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (g.depenses.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    nbVirements == 0
                        ? StatusPill(
                            text: 'Tout est réglé',
                            fg: pc.pos,
                            bg: pc.posBg,
                            icon: Icons.check_circle_rounded)
                        : StatusPill(
                            text: '$nbVirements virement(s) à effectuer',
                            fg: pc.warn,
                            bg: pc.warnBg,
                            icon: Icons.pending_actions_rounded),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) =>
                  v == 'rename' ? _renommer(context, s) : _supprimer(context, s),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Renommer')),
                PopupMenuItem(value: 'delete', child: Text('Supprimer')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sombre = Theme.of(context).brightness == Brightness.dark;
    return ListenableBuilder(
      listenable: groupes,
      builder: (context, _) {
        final liste = groupes.groupes;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: const Row(children: [
              PartageLogo(size: 32),
              SizedBox(width: 10),
              PartageWordmark(),
            ]),
            actions: [
              IconButton(
                tooltip: sombre ? 'Mode clair' : 'Mode sombre',
                icon: Icon(sombre ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
                onPressed: () =>
                    themeModeNotifier.value = sombre ? ThemeMode.light : ThemeMode.dark,
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _creer(context),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Groupe'),
          ),
          body: liste.isEmpty
              ? const EmptyState(
                  icon: Icons.groups_rounded,
                  text: 'Aucun groupe.\nAppuyez sur « Groupe » pour en créer un.')
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text('Mes groupes',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    for (final s in liste) _carte(context, s),
                  ],
                ),
        );
      },
    );
  }
}