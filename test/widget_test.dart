import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:savings_challenge/data/providers/challenge_provider.dart';
import 'package:savings_challenge/data/providers/sync_provider.dart';
import 'package:savings_challenge/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<SharedPreferences> setupPrefs({
    bool onboardingDone = true,
    Map<String, Object>? extra,
  }) async {
    final values = <String, Object>{
      if (onboardingDone) 'onboarding_completed_v1': true,
      ...?extra,
    };
    SharedPreferences.setMockInitialValues(values);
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

    await tester.ensureVisible(find.text('Mark as saved'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as saved'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mark Rs 1'));
    await tester.pumpAndSettle();

    expect(find.text('Saved Rs 1'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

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

  group('First-launch onboarding flow', () {
    testWidgets('First launch shows welcome with logo, Use offline, Privacy & Terms, and persists across restart',
        (tester) async {
      final prefs = await setupPrefs(onboardingDone: false);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const SavingsChallengeApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gullak'), findsOneWidget);
      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(find.text('Use offline'), findsOneWidget);
      expect(find.text('Privacy'), findsOneWidget);
      expect(find.text('Terms'), findsOneWidget);

      await tester.tap(find.text('Use offline'));
      await tester.pumpAndSettle();

      expect(find.text('Use offline'), findsNothing);
      expect(prefs.getBool('onboarding_completed_v1'), isTrue);

      // Simulated app restart -> goes straight into AppShell
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const SavingsChallengeApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Use offline'), findsNothing);
      expect(find.text('Home'), findsWidgets);
    });

    testWidgets('User with saved tiles who never saw welcome sees it once without losing data',
        (tester) async {
      final prefs = await setupPrefs(
        onboardingDone: false,
        extra: {
          'savings_challenge_data_v1': jsonEncode({
            'version': 2,
            'config': {
              'startDate': DateTime(2026, 1, 1).toIso8601String(),
              'maxAmount': 365,
            },
            'entries': [
              {
                'amount': 50,
                'savedAt': DateTime(2026, 1, 2).toIso8601String(),
              }
            ],
          }),
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const SavingsChallengeApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Sees welcome screen once
      expect(find.text('Use offline'), findsOneWidget);

      await tester.tap(find.text('Use offline'));
      await tester.pumpAndSettle();

      // Existing saved tile Rs 50 is still intact
      expect(find.text('Rs 50'), findsWidgets);
      expect(prefs.getBool('onboarding_completed_v1'), isTrue);
    });

    testWidgets('Signed-in user on restart sees Reconnect button (no onboarding) and Sign out shows login menu again',
        (tester) async {
      final prefs = await setupPrefs(
        onboardingDone: true,
        extra: {
          'active_google_account_v1': jsonEncode({
            'accountId': 'user_1',
            'email': 'user1@example.com',
          }),
        },
      );

      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const SavingsChallengeApp(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Use offline'), findsNothing);
      expect(find.text('Reconnect'), findsOneWidget);

      await container
          .read(syncProvider.notifier)
          .signOut(removeLocalAccountData: false);
      await tester.pumpAndSettle();

      // After logout (and on refresh), login menu appears again
      expect(find.text('Sign in with Google'), findsOneWidget);
      expect(find.text('Use offline'), findsOneWidget);
      expect(prefs.getBool('onboarding_completed_v1'), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    });
  });
}
