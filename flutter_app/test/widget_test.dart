import 'package:depenses_partagees/core/state/groupes_state.dart';
import 'package:depenses_partagees/core/ui/groupes_list_screen.dart';
import 'package:depenses_partagees/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('App starts', (tester) async {
    SharedPreferences.setMockInitialValues({});

    final groupes = await tester.runAsync(() => GroupesState.charger());

    await tester.pumpWidget(MyApp(groupes: groupes!));
    await tester.pump();

    expect(find.byType(GroupesListScreen), findsOneWidget);
  });
}