import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/url_opener.dart';
import '../../core/theme/app_theme.dart';
import '../../data/providers/onboarding_provider.dart';
import '../../data/providers/sync_provider.dart';
import '../../widgets/section_card.dart';

/// First-launch welcome screen (shown once per device).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  bool _showSyncPrompt = false;

  Future<bool?> _askMoveGuestDialog(
    BuildContext context,
    String email,
    int guestCount,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Combine local savings?'),
        content: Text(
          'You have $guestCount saved tile(s) on this device. Move them into $email?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(null),
            child: const Text('Cancel'),
          ),
          OutlinedButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep separate'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Combine'),
          ),
        ],
      ),
    );
  }

  Future<void> _handleSignIn() async {
    final ok = await ref.read(syncProvider.notifier).signInAndSync(
          enableSyncImmediately: false,
          askMoveGuestData: (email, count) =>
              _askMoveGuestDialog(context, email, count),
        );
    if (ok && mounted) {
      setState(() => _showSyncPrompt = true);
    }
  }

  Future<void> _handleUseOffline() async {
    await ref.read(onboardingCompletedProvider.notifier).completeOnboarding();
  }

  Future<void> _handleTurnOnSync() async {
    await ref.read(syncProvider.notifier).setSyncEnabled(true);
    await ref.read(onboardingCompletedProvider.notifier).completeOnboarding();
  }

  Future<void> _handleSyncNotNow() async {
    await ref.read(syncProvider.notifier).setSyncEnabled(false);
    await ref.read(onboardingCompletedProvider.notifier).completeOnboarding();
  }

  void _openLegal({required bool isPrivacy}) {
    if (kIsWeb) {
      openRelativePage(isPrivacy ? '../privacy.html' : '../terms.html');
      return;
    }
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isPrivacy ? 'Privacy Policy' : 'Terms of Service'),
        content: Text(
          isPrivacy
              ? 'Gullak stores your savings locally on your device. If you enable optional Google Drive sync, your Google email identifies your account and data is stored only in your own Drive appDataFolder.'
              : 'Gullak is a personal savings tracker for the 365-day saving challenge. It does not hold money or provide financial advice.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sync = ref.watch(syncProvider);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: SectionCard(
                padding: const EdgeInsets.all(28),
                child: _showSyncPrompt
                    ? _buildSyncPromptStep(context, colors, sync)
                    : _buildWelcomeStep(context, colors, sync),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWelcomeStep(
    BuildContext context,
    AppColors colors,
    SyncState sync,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'assets/icon/app_icon.png',
              width: 64,
              height: 64,
              fit: BoxFit.cover,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Gullak',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Save Rs 1 to Rs 365 at your own pace, offline or synced.',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: colors.mutedText),
        ),
        const SizedBox(height: 24),
        if (sync.errorMessage != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color:
                    Theme.of(context).colorScheme.error.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              sync.errorMessage!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        FilledButton.icon(
          onPressed: sync.isSyncing ? null : _handleSignIn,
          icon: const Icon(Icons.login_rounded, size: 18),
          label: Text(
            sync.isSyncing
                ? 'Signing in...'
                : sync.errorMessage != null
                    ? 'Retry Sign in with Google'
                    : 'Sign in with Google',
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: _handleUseOffline,
          child: const Text('Use offline'),
        ),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => _openLegal(isPrivacy: true),
              style: TextButton.styleFrom(
                foregroundColor: colors.mutedText,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Privacy', style: TextStyle(fontSize: 12)),
            ),
            Text('·', style: TextStyle(color: colors.mutedText, fontSize: 12)),
            TextButton(
              onPressed: () => _openLegal(isPrivacy: false),
              style: TextButton.styleFrom(
                foregroundColor: colors.mutedText,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Terms', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildSyncPromptStep(
    BuildContext context,
    AppColors colors,
    SyncState sync,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.cloud_sync_outlined,
              color: colors.accent,
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Turn on cloud sync?',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Your savings data goes only to your own Google Drive.',
          textAlign: TextAlign.center,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: colors.mutedText),
        ),
        if (sync.account != null) ...[
          const SizedBox(height: 10),
          Text(
            'Signed in as ${sync.account!.email}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 22),
        FilledButton(
          onPressed: sync.isSyncing ? null : _handleTurnOnSync,
          child: Text(sync.isSyncing ? 'Syncing...' : 'Turn on'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: sync.isSyncing ? null : _handleSyncNotNow,
          child: const Text('Not now'),
        ),
      ],
    );
  }
}
