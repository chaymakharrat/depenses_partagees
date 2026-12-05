import 'package:flutter/material.dart';
import 'core/state/groupes_state.dart';
import 'core/ui/app_theme.dart';
import 'core/ui/groupes_list_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final groupes = await GroupesState.charger();
  runApp(MyApp(groupes: groupes));
}

class MyApp extends StatelessWidget {
  final GroupesState groupes;
  const MyApp({super.key, required this.groupes});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, mode, _) => MaterialApp(
        title: 'Partage.',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: mode,
        home: GroupesListScreen(groupes: groupes),
      ),
    );
  }
}