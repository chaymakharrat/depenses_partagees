import 'package:flutter/material.dart';
import '../services/date_utils.dart';
import '../services/filtre_service.dart';
import '../services/montant_utils.dart';
import '../state/app_state.dart';
import 'app_theme.dart';
import 'common.dart';
import 'expense_form.dart';

class ExpensesScreen extends StatefulWidget {
  final AppState state;
  const ExpensesScreen({super.key, required this.state});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String _recherche = '';
  String? _categorie;
  String? _membre; // filtre par membre (payeur ou bénéficiaire)
  DateTimeRange? _periode; // filtre par période (bornes incluses)
  bool _nonSoldees = false;
  TriDepense _tri = TriDepense.dateDesc;

  void _ajouter() {
    if (widget.state.groupe.membres.isEmpty) {
      toast(context, "Ajoutez d'abord des membres dans l'onglet Groupe.", erreur: true);
      return;
    }
    showExpenseForm(context, widget.state);
  }

  Future<void> _choisirPeriode() async {
    final p = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDateRange: _periode,
      saveText: 'Appliquer',
    );
    if (p != null) setState(() => _periode = p);
  }

  Widget _chip(Widget chip) =>
      Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: chip);

  String _libellePeriode() {
    final p = _periode!;
    return '${AppDateUtils.formatFr(AppDateUtils.toIso(p.start))} → '
        '${AppDateUtils.formatFr(AppDateUtils.toIso(p.end))}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pc = context.pc;
    final g = widget.state.groupe;

    final cats = <String>[...categories];
    for (final d in g.depenses) {
      if (!cats.any((c) => c.toLowerCase() == d.categorie.toLowerCase())) cats.add(d.categorie);
    }

    // Fermeture de filtrage (F9) : catégorie + membre + période + recherche + statut.
    final filtre = FiltreService.creerFiltre(
      categorie: _categorie,
      membre: _membre,
      dateDebut: _periode == null ? null : AppDateUtils.toIso(_periode!.start),
      dateFin: _periode == null ? null : AppDateUtils.toIso(_periode!.end),
      recherche: _recherche,
      soldee: _nonSoldees ? false : null,
    );
    final liste = FiltreService.trierDepenses(
      FiltreService.filtrerDepenses(g.depenses, filtre),
      cle: _tri.cle,
      decroissant: _tri.decroissant,
    );
    final total = liste.fold<int>(0, (a, d) => a + d.montant);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dépenses'),
        actions: [
          PopupMenuButton<TriDepense>(
            icon: const Icon(Icons.sort_rounded),
            tooltip: 'Trier',
            onSelected: (t) => setState(() => _tri = t),
            itemBuilder: (_) => [
              for (final t in TriDepense.values)
                CheckedPopupMenuItem(value: t, checked: t == _tri, child: Text(t.label)),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _ajouter,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Dépense'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _recherche = v),
              decoration: const InputDecoration(
                hintText: 'Rechercher une description, un payeur…',
                prefixIcon: Icon(Icons.search_rounded),
                isDense: true,
              ),
            ),
          ),
          // Ligne 1 : statut, période, catégories
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _chip(FilterChip(
                  label: const Text('Non soldées'),
                  selected: _nonSoldees,
                  onSelected: (v) => setState(() => _nonSoldees = v),
                )),
                _chip(InputChip(
                  avatar: const Icon(Icons.date_range_rounded, size: 18),
                  label: Text(_periode == null ? 'Période' : _libellePeriode()),
                  selected: _periode != null,
                  onPressed: _choisirPeriode,
                  onDeleted: _periode == null ? null : () => setState(() => _periode = null),
                )),
                _chip(ChoiceChip(
                  label: const Text('Toutes catégories'),
                  selected: _categorie == null,
                  onSelected: (_) => setState(() => _categorie = null),
                )),
                for (final c in cats)
                  _chip(ChoiceChip(
                    avatar: Icon(iconeCategorie(c), size: 18),
                    label: Text(c),
                    selected: _categorie?.toLowerCase() == c.toLowerCase(),
                    onSelected: (v) => setState(() => _categorie = v ? c : null),
                  )),
              ],
            ),
          ),
          // Ligne 2 : membres
          if (g.membres.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _chip(ChoiceChip(
                    label: const Text('Tous les membres'),
                    selected: _membre == null,
                    onSelected: (_) => setState(() => _membre = null),
                  )),
                  for (final m in g.membres)
                    _chip(ChoiceChip(
                      avatar: MembreAvatar(nom: m.nom, rayon: 10),
                      label: Text(m.nom),
                      selected: _membre?.toLowerCase() == m.nom.toLowerCase(),
                      onSelected: (v) => setState(() => _membre = v ? m.nom : null),
                    )),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Row(
              children: [
                Text('${liste.length} dépense(s)', style: Theme.of(context).textTheme.bodySmall),
                const Spacer(),
                Text(MontantUtils.formatMontant(total),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          Expanded(
            child: liste.isEmpty
                ? const EmptyState(
                    icon: Icons.receipt_long_rounded,
                    text: 'Aucune dépense.\nAppuyez sur « Dépense » pour en ajouter une.')
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: liste.length,
                    itemBuilder: (context, i) {
                      final d = liste[i];
                      final titre = d.description.isEmpty ? d.categorie : d.description;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Dismissible(
                          key: ValueKey('dep-${d.id}'),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            decoration: BoxDecoration(
                              color: cs.errorContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.delete_rounded, color: cs.onErrorContainer),
                          ),
                          confirmDismiss: (_) => confirmer(
                              context, 'Supprimer ?', '« $titre » sera supprimée.',
                              action: 'Supprimer'),
                          onDismissed: (_) {
                            final err = widget.state.supprimerDepense(d.id);
                            if (err != null) {
                              toast(context, err, erreur: true);
                            } else {
                              toast(context, 'Dépense supprimée');
                            }
                          },
                          child: AppCard(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            onTap: () => showExpenseForm(context, widget.state, existante: d),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: cs.primaryContainer,
                                child: Icon(iconeCategorie(d.categorie), color: cs.onPrimaryContainer),
                              ),
                              title: Text(titre, style: const TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                '${d.payeur.nom} a payé · ${AppDateUtils.formatFr(d.date)}\n'
                                'Pour : ${d.beneficiaires.map((b) => b.nom).join(', ')}',
                              ),
                              isThreeLine: true,
                              trailing: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(MontantUtils.formatMontant(d.montant),
                                      style: const TextStyle(fontWeight: FontWeight.w800)),
                                  Text(d.soldee ? 'Soldée' : 'Non soldée',
                                      style: TextStyle(
                                          color: d.soldee ? pc.pos : pc.warn,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}