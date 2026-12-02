import 'package:flutter/material.dart';
import '../services/bilan_service.dart';
import '../services/montant_utils.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'common.dart';

class BilanScreen extends StatelessWidget {
  final AppState state;
  const BilanScreen({super.key, required this.state});

  Future<void> _solder(BuildContext context) async {
    final ok = await confirmer(
        context, 'Tout marquer comme soldé ?', 'Toutes les dépenses seront marquées comme réglées.',
        action: 'Marquer');
    if (!ok || !context.mounted) return;
    final n = state.marquerSoldees();
    toast(context, '$n dépense(s) soldée(s)');
  }

  /// Barre centrée : rouge vers la gauche (à payer), vert vers la droite (à recevoir).
  Widget _track(BuildContext context, int solde, int maxAbs) {
    final cs = Theme.of(context).colorScheme;
    final pc = context.pc;
    final ratio = maxAbs == 0 ? 0.0 : (solde.abs() / maxAbs).clamp(0.0, 1.0);
    Widget bar(Color c, BorderRadius r) => Container(
        height: 8, decoration: BoxDecoration(color: c, borderRadius: r));
    return Container(
      height: 8,
      decoration: BoxDecoration(color: pc.soft, borderRadius: BorderRadius.circular(99)),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: FractionallySizedBox(
                widthFactor: solde < 0 ? ratio : 0,
                child: bar(pc.neg, const BorderRadius.horizontal(left: Radius.circular(99))),
              ),
            ),
          ),
          Container(width: 2, height: 14, color: cs.onSurfaceVariant.withAlpha(120)),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: solde > 0 ? ratio : 0,
                child: bar(pc.pos, const BorderRadius.horizontal(right: Radius.circular(99))),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _virement(String deb, String cred, int montant) {
    const blanc = Colors.white;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(26),
        border: Border.all(color: Colors.white.withAlpha(46)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Row(
            children: [
              MembreAvatar(nom: deb, rayon: 14),
              const SizedBox(width: 8),
              Expanded(
                child: Text(deb,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: blanc, fontWeight: FontWeight.w600)),
              ),
              const Icon(Icons.arrow_forward_rounded, color: blanc, size: 18),
              const SizedBox(width: 8),
              MembreAvatar(nom: cred, rayon: 14),
              const SizedBox(width: 8),
              Expanded(
                child: Text(cred,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: blanc, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(color: Colors.white.withAlpha(46), height: 1),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(MontantUtils.formatMontant(montant),
                style: const TextStyle(color: blanc, fontWeight: FontWeight.w800, fontSize: 18)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pc = context.pc;
    final g = state.groupe;
    final soldes = BilanService.calculerSoldes(g);
    final virements = BilanService.regler(soldes);
    final controleOk = BilanService.verifierSoldes(soldes);
    final somme = soldes.values.fold<int>(0, (a, v) => a + v);
    final noms = soldes.keys.toList()..sort((a, b) => soldes[b]!.compareTo(soldes[a]!));
    final maxAbs = soldes.values.fold<int>(0, (a, v) => v.abs() > a ? v.abs() : a);
    final maxVirements = noms.length > 1 ? noms.length - 1 : 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Bilan')),
      body: noms.isEmpty
          ? const EmptyState(icon: Icons.groups_rounded, text: 'Ajoutez des membres pour voir le bilan.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: virements.isEmpty
                      ? StatusPill(
                          text: 'Tout est réglé',
                          fg: pc.pos,
                          bg: pc.posBg,
                          icon: Icons.check_circle_rounded)
                      : StatusPill(
                          text: '${virements.length} virement(s) à effectuer',
                          fg: pc.warn,
                          bg: pc.warnBg,
                          icon: Icons.pending_actions_rounded),
                ),
                const SizedBox(height: 16),
                AppCard(
                  color: pc.planBg,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Qui paie qui',
                          style: TextStyle(
                              color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text(
                        virements.isEmpty
                            ? 'Équilibre parfait.'
                            : '${virements.length} virement(s) suffisent (max $maxVirements).',
                        style: TextStyle(color: Colors.white.withAlpha(204), fontSize: 13),
                      ),
                      if (virements.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Text('Aucun virement nécessaire.',
                              style: TextStyle(color: Colors.white)),
                        ),
                      for (final v in virements) _virement(v.debiteur, v.crediteur, v.montant),
                    ],
                  ),
                ),
                const SectionTitle('Soldes individuels'),
                AppCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < noms.length; i++) ...[
                        if (i > 0) Divider(color: cs.outline, height: 24),
                        Row(
                          children: [
                            MembreAvatar(nom: noms[i], rayon: 16),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(noms[i],
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            ),
                            Text(
                              MontantUtils.formatMontant(soldes[noms[i]]!, showPlus: true),
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: soldes[noms[i]]! > 0
                                    ? pc.pos
                                    : (soldes[noms[i]]! < 0 ? pc.neg : cs.onSurfaceVariant),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _track(context, soldes[noms[i]]!, maxAbs),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Contrôle exigé par l'énoncé : somme des soldes nulle (tolérance 0,01).
                Row(
                  children: [
                    Icon(controleOk ? Icons.verified_rounded : Icons.error_rounded,
                        size: 18, color: controleOk ? pc.pos : pc.neg),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Σ soldes = ${MontantUtils.formatMontant(somme)} '
                        '${controleOk ? "✓ (tolérance 0,01)" : "✗ DÉSÉQUILIBRÉ"}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (g.depenses.any((d) => !d.soldee))
                  FilledButton.icon(
                    onPressed: () => _solder(context),
                    icon: const Icon(Icons.done_all_rounded),
                    label: const Text('Marquer tout comme soldé'),
                  ),
              ],
            ),
    );
  }
}