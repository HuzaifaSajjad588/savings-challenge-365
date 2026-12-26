import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'data/providers/challenge_provider.dart';
import 'data/providers/settings_provider.dart';
import 'data/providers/sync_provider.dart';
import 'features/shell/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();

  // Skip notification setup on web.
  if (!kIsWeb) {
    await NotificationService.instance.init();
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

    return MaterialApp(
      title: 'TileSave 365',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: settings.themeMode,
      home: const AppShell(),
    );
  }
}
