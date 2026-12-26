import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'data/providers/challenge_provider.dart';
import 'data/providers/onboarding_provider.dart';
import 'data/providers/settings_provider.dart';
import 'data/providers/sync_provider.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Initialize local notifications only on Android without blocking first frame.
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    NotificationService.instance.init();
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        if (kIsWeb)
          onChallengeLocalChangeProvider.overrideWith(
            (ref) => () => ref.read(syncProvider.notifier).onLocalDataChanged(),
          ),
      ],
      child: const SavingsChallengeApp(),
    ),
  );
}

class SavingsChallengeApp extends ConsumerWidget {
  const SavingsChallengeApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final onboardingDone = ref.watch(onboardingCompletedProvider);

    return MaterialApp(
      title: 'Gullak',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      home: onboardingDone ? const AppShell() : const OnboardingScreen(),
    );
  }
}
