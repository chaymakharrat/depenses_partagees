import 'package:depenses_partagees/core/state/app_state.dart';
import 'package:depenses_partagees/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('App starts', (tester) async {
    await tester.pumpWidget(MyApp(state: AppState()));
    expect(find.text('Mon groupe'), findsWidgets);
  });
}