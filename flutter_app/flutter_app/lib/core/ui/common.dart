import 'package:flutter/material.dart';
import '../constants/app_categories.dart';

void toast(BuildContext context, String message, {bool erreur = false}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(message),
    behavior: SnackBarBehavior.floating,
    backgroundColor: erreur ? Theme.of(context).colorScheme.error : null,
  ));
}

Future<bool> confirmer(BuildContext context, String titre, String message,
    {String action = 'Confirmer'}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titre),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
      ],
    ),
  );
  return ok ?? false;
}

Future<String?> saisirTexte(BuildContext context,
    {required String titre, String initial = '', String label = 'Nom'}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(titre),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(ctx, v),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('OK')),
      ],
    ),
  );
}

/// Une seule liste de catégories pour toute l'app (avant : 2 listes incohérentes).
const categories = AppCategories.defaults;

IconData iconeCategorie(String c) => AppCategories.resolve(c).icon;

/// Palette des avatars (identique au tableau de bord HTML) avec un hachage mieux réparti.
Color couleurMembre(String nom) {
  const palette = [
    Color(0xFF1F3A5F),
    Color(0xFF7A3E4D),
    Color(0xFF3F6B4F),
    Color(0xFF2F6F6A),
    Color(0xFF475569),
    Color(0xFF8A5A83),
    Color(0xFF6B7FA3),
    Color(0xFF9A6700),
  ];
  var h = 7;
  for (final c in nom.trim().toLowerCase().codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return palette[h % palette.length];
}

String _initiales(String nom) {
  final n = nom.trim();
  if (n.isEmpty) return '?';
  final p = n.split(RegExp(r'\s+'));
  if (p.length > 1) return (p[0][0] + p[1][0]).toUpperCase();
  return n.substring(0, n.length > 1 ? 2 : 1).toUpperCase();
}

class MembreAvatar extends StatelessWidget {
  final String nom;
  final double rayon;
  const MembreAvatar({super.key, required this.nom, this.rayon = 20});

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: rayon,
      backgroundColor: couleurMembre(nom),
      child: Text(
        _initiales(nom),
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: rayon * 0.7),
      ),
    );
  }
}

/// Carte plate : fond surface + bordure fine, rayon 12 (comme le HTML).
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: color ?? cs.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: color == null ? BorderSide(color: cs.outline) : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  const SectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(text,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
    );
  }
}

/// Pastille de statut (équivalent des .pill du HTML).
class StatusPill extends StatelessWidget {
  final String text;
  final Color fg;
  final Color bg;
  final IconData? icon;
  const StatusPill({super.key, required this.text, required this.fg, required this.bg, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 16, color: fg), const SizedBox(width: 6)],
        Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: 13)),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}