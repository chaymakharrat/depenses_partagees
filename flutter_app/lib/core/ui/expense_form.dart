import 'package:flutter/material.dart';
import '../models/depense.dart';
import '../services/date_utils.dart';
import '../services/montant_utils.dart';
import '../state/app_state.dart';
import 'common.dart';

/// Formulaire (feuille du bas) pour ajouter ou modifier une dépense.
Future<void> showExpenseForm(BuildContext context, AppState state, {Depense? existante}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _ExpenseForm(state: state, existante: existante),
  );
}

class _ExpenseForm extends StatefulWidget {
  final AppState state;
  final Depense? existante;
  const _ExpenseForm({required this.state, this.existante});

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  late final TextEditingController _montant;
  late final TextEditingController _desc;
  late String _categorie;
  late String _payeur;
  late Set<String> _benefs;
  late DateTime _date;
  late bool _soldee;

  @override
  void initState() {
    super.initState();
    final e = widget.existante;
    final noms = widget.state.groupe.membres.map((m) => m.nom).toList();
    _montant = TextEditingController(text: e == null ? '' : MontantUtils.formatSaisie(e.montant));
    _desc = TextEditingController(text: e?.description ?? '');
    _categorie = e?.categorie ?? categories.first;
    _payeur = e?.payeur.nom ?? noms.first;
    _benefs = e != null ? e.beneficiaires.map((b) => b.nom).toSet() : noms.toSet();
    _date = e != null ? AppDateUtils.parseStrict(e.date) : DateTime.now();
    _soldee = e?.soldee ?? false;
  }

  @override
  void dispose() {
    _montant.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _choisirDate() async {
    final aujourdhui = DateTime.now();
    final p = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(aujourdhui) ? aujourdhui : _date,
      firstDate: DateTime(2020),
      lastDate: aujourdhui, // les jours futurs sont grisés
    );
    if (p != null) setState(() => _date = p);
  }

  void _enregistrer() {
    final e = widget.existante;
    final date = AppDateUtils.toIso(_date);

    final errDate = AppDateUtils.erreurDateFuture(date);
    if (errDate != null) {
      toast(context, errDate, erreur: true);
      return;
    }

    final benefs = _benefs.toList();
    final err = e == null
        ? widget.state.ajouterDepense(
            date: date,
            montant: _montant.text,
            payeur: _payeur,
            beneficiaires: benefs,
            categorie: _categorie,
            description: _desc.text,
          )
        : widget.state.modifierDepense(
            e.id,
            date: date,
            montant: _montant.text,
            payeur: _payeur,
            beneficiaires: benefs,
            categorie: _categorie,
            description: _desc.text,
            soldee: _soldee,
          );
    if (err != null) {
      toast(context, err, erreur: true);
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final noms = widget.state.groupe.membres.map((m) => m.nom).toList();
    final cats = <String>{...categories, _categorie}.toList();
    final edition = widget.existante != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(edition ? 'Modifier la dépense' : 'Nouvelle dépense',
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            TextField(
              controller: _montant,
              autofocus: !edition,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Montant',
                suffixText: 'TND',
                prefixIcon: Icon(Icons.payments_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SectionTitle('Catégorie'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in cats)
                  ChoiceChip(
                    avatar: Icon(iconeCategorie(c), size: 18),
                    label: Text(c),
                    selected: _categorie == c,
                    onSelected: (_) => setState(() => _categorie = c),
                  ),
              ],
            ),
            const SectionTitle('Payé par'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final n in noms)
                  ChoiceChip(
                    avatar: MembreAvatar(nom: n, rayon: 10),
                    label: Text(n),
                    selected: _payeur == n,
                    onSelected: (_) => setState(() => _payeur = n),
                  ),
              ],
            ),
            const SectionTitle('Partagé entre'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final n in noms)
                  FilterChip(
                    label: Text(n),
                    selected: _benefs.contains(n),
                    onSelected: (v) => setState(() {
                      if (v) {
                        _benefs.add(n);
                      } else {
                        _benefs.remove(n);
                      }
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_rounded),
              title: Text(AppDateUtils.formatFr(AppDateUtils.toIso(_date))),
              trailing: const Icon(Icons.edit_calendar_rounded),
              onTap: _choisirDate,
            ),
            if (edition)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Dépense soldée'),
                value: _soldee,
                onChanged: (v) => setState(() => _soldee = v),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _enregistrer,
                icon: const Icon(Icons.check_rounded),
                label: const Text('Enregistrer'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
