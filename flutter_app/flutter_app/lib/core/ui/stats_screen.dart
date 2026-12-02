import 'package:flutter/material.dart';
import '../services/date_utils.dart';
import '../services/montant_utils.dart';
import '../services/stats_service.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'common.dart';

class StatsScreen extends StatelessWidget {
  final AppState state;
  const StatsScreen({super.key, required this.state});

  Widget _bar(
    BuildContext context, {
    required String label,
    required int montant,
    required double pct,
    required Color color,
    String? sous,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
              Text('${MontantUtils.formatMontant(montant)}  (${pct.toStringAsFixed(1)}%)',
                  style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
            ],
          ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: (pct / 100).clamp(0.0, 1.0).toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, v, _) => ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: v,
                minHeight: 10,
                color: color,
                backgroundColor: context.pc.soft,
              ),
            ),
          ),
          if (sous != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(sous, style: Theme.of(context).textTheme.bodySmall),
            ),
        ],
      ),
    );
  }

  Widget _kpi(BuildContext context, String label, String valeur, {Color? couleur}) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(),
                style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5)),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(valeur,
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800, color: couleur ?? cs.onSurface)),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pc = context.pc;
    final palette = chartPalette(context);
    final stats = StatsService.calculer(state.groupe);

    return Scaffold(
      appBar: AppBar(title: const Text('Statistiques')),
      body: stats.nombreDepenses == 0
          ? const EmptyState(icon: Icons.bar_chart_rounded, text: 'Ajoutez des dépenses pour voir les statistiques.')
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Row(
                  children: [
                    _kpi(context, 'Total', MontantUtils.formatMontant(stats.totalGeneral)),
                    const SizedBox(width: 12),
                    _kpi(context, 'Dépenses', '${stats.nombreDepenses}'),
                    const SizedBox(width: 12),
                    _kpi(context, 'Non soldées', '${stats.nombreNonSoldees}',
                        couleur: stats.nombreNonSoldees == 0 ? pc.pos : pc.warn),
                  ],
                ),
                const SectionTitle('Par catégorie (% du total)'),
                AppCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < stats.parCategorie.length; i++)
                        _bar(context,
                            label: stats.parCategorie[i].label,
                            montant: stats.parCategorie[i].montant,
                            pct: stats.parCategorie[i].pourcentage,
                            color: palette[i % palette.length]),
                    ],
                  ),
                ),
                const SectionTitle('Par membre (payé)'),
                AppCard(
                  child: Column(
                    children: [
                      for (final e in stats.parMembre)
                        _bar(context,
                            label: e.label,
                            montant: e.montant,
                            pct: e.pourcentage,
                            color: couleurMembre(e.label),
                            sous: 'Part due : ${MontantUtils.formatMontant(e.montantSecondaire ?? 0)}'),
                    ],
                  ),
                ),
                const SectionTitle('Par mois'),
                AppCard(
                  child: Column(
                    children: [
                      for (final e in stats.parMois)
                        _bar(context,
                            label: AppDateUtils.formatMoisFr(e.label),
                            montant: e.montant,
                            pct: e.pourcentage,
                            color: Theme.of(context).colorScheme.primary),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}