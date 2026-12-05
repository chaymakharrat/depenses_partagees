import 'package:flutter/material.dart';
import '../state/app_state.dart';
import 'bilan_screen.dart';
import 'expenses_screen.dart';
import 'group_screen.dart';
import 'stats_screen.dart';

/// Coque de l'application : barre de navigation du bas + 4 onglets.
class HomeScreen extends StatefulWidget {
  final AppState state;
  final VoidCallback? onSupprimerGroupe;
  const HomeScreen({super.key, required this.state, this.onSupprimerGroupe});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;

  Widget _page() {
    final s = widget.state;
    switch (_index) {
      case 0:
        return GroupScreen(state: s, onSupprimerGroupe: widget.onSupprimerGroupe);
      case 1:
        return ExpensesScreen(state: s);
      case 2:
        return BilanScreen(state: s);
      default:
        return StatsScreen(state: s);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.state,
      builder: (context, _) => Scaffold(
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: KeyedSubtree(key: ValueKey(_index), child: _page()),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups_rounded), label: 'Groupe'),
            NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Dépenses'),
            NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                label: 'Bilan'),
            NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart_rounded),
                label: 'Stats'),
          ],
        ),
      ),
    );
  }
}
