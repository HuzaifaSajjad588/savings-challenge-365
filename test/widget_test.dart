import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:savings_challenge/data/providers/challenge_provider.dart';
import 'package:savings_challenge/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> setupPrefs() async {
    SharedPreferences.setMockInitialValues({});
    return SharedPreferences.getInstance();
  }

  testWidgets('AppShell renders all 5 navigation tabs', (tester) async {
    final prefs = await setupPrefs();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const SavingsChallengeApp(),
      ),
    );

    expect(find.text('Home'), findsWidgets);
    expect(find.text('Tiles'), findsWidgets);
    expect(find.text('Calendar'), findsWidgets);
    expect(find.text('Trends'), findsWidgets);
    expect(find.text('Settings'), findsWidgets);

    await tester.tap(find.text('Tiles').last);
    await tester.pumpAndSettle();
    expect(find.text('Saving Tiles'), findsOneWidget);

    await tester.tap(find.text('Calendar').last);
    await tester.pumpAndSettle();
    expect(find.text('Calendar'), findsWidgets);

    await tester.tap(find.text('Trends').last);
    await tester.pumpAndSettle();
    expect(find.text('No trend data yet'), findsOneWidget);

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Appearance'), findsOneWidget);
  });

  testWidgets('Marking Today\'s Suggestion updates total and Undo reverts it',
      (tester) async {
    final prefs = await setupPrefs();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const SavingsChallengeApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap "Mark as saved" for Day 1 (Rs 1)
    await tester.ensureVisible(find.text('Mark as saved'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as saved'));
    await tester.pumpAndSettle();

    // Confirm in bottom sheet
    await tester.tap(find.text('Mark Rs 1'));
    await tester.pumpAndSettle();

    expect(find.text('Saved Rs 1'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    // Tap Undo in snackbar
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    // Scroll back to top and confirm 0 / 365
    await tester.drag(find.byType(ListView).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('0 / 365'), findsOneWidget);
  });

  testWidgets('Theme switcher in Settings updates MaterialApp themeMode',
      (tester) async {
    final prefs = await setupPrefs();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
        child: const SavingsChallengeApp(),
      ),
    );

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
