import 'package:flutter/material.dart';
import '../services/date_utils.dart';
import '../services/remboursement_service.dart';
import '../state/app_state.dart';
import 'common.dart';

/// Feuille du bas : enregistrer « X a remboursé Y ». Le montant peut être partiel.
Future<void> showRemboursementForm(
  BuildContext context,
  AppState state, {
  String? de,
  String? a,
  int? montant,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (_) => _Form(state: state, de: de, a: a, montant: montant),
  );
}

class _Form extends StatefulWidget {
  final AppState state;
  final String? de, a;
  final int? montant;
  const _Form({required this.state, this.de, this.a, this.montant});

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late final TextEditingController _montant;
  final _note = TextEditingController();
  late String _de;
  late String _a;
  DateTime _date = DateTime.now();

  List<String> get _noms =>
      widget.state.groupe.membres.map((m) => m.nom).toList();

  @override
  void initState() {
    super.initState();
    final noms = _noms;
    _de = widget.de ?? noms.first;
    _a = widget.a ?? noms.firstWhere((n) => n != _de, orElse: () => noms.first);
    _montant = TextEditingController(
      text: widget.montant == null
          ? ''
          : RemboursementService.formaterSaisie(widget.montant!),
    );
  }

  @override
  void dispose() {
    _montant.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _choisirDate() async {
    final aujourdhui = DateTime.now();
    final p = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(aujourdhui) ? aujourdhui : _date,
      firstDate: DateTime(2020),
      lastDate: aujourdhui,
    );
    if (p != null) setState(() => _date = p);
  }

  void _enregistrer() {
    final err = widget.state.ajouterRemboursement(
      de: _de,
      a: _a,
      montant: _montant.text,
      date: AppDateUtils.toIso(_date),
      note: _note.text,
    );
    if (err != null) {
      toast(context, err, erreur: true);
      return;
    }
    toast(context, 'Remboursement enregistré');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final noms = _noms;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Enregistrer un remboursement',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SectionTitle('Qui rembourse ?'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final n in noms)
                  ChoiceChip(
                    avatar: MembreAvatar(nom: n, rayon: 10),
                    label: Text(n),
                    selected: _de == n,
                    onSelected: (_) => setState(() {
                      _de = n;
                      if (_a == n) _a = noms.firstWhere((x) => x != n);
                    }),
                  ),
              ],
            ),
            const SectionTitle('Qui reçoit ?'),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final n in noms)
                  ChoiceChip(
                    avatar: MembreAvatar(nom: n, rayon: 10),
                    label: Text(n),
                    selected: _a == n,
                    onSelected: (_) => setState(() {
                      _a = n;
                      if (_de == n) _de = noms.firstWhere((x) => x != n);
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _montant,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Montant (partiel possible)',
                suffixText: 'TND',
                prefixIcon: Icon(Icons.payments_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Note (optionnel)',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_rounded),
              title: Text(AppDateUtils.formatFr(AppDateUtils.toIso(_date))),
              trailing: const Icon(Icons.edit_calendar_rounded),
              onTap: _choisirDate,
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
