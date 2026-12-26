import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/backup_io.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/url_opener.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/challenge_provider.dart';
import '../../data/providers/settings_provider.dart';
import '../../data/providers/sync_provider.dart';
import '../../widgets/section_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenge = ref.watch(challengeProvider);
    final settings = ref.watch(settingsProvider);
    final sync = ref.watch(syncProvider);
    final colors = context.appColors;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Appearance
        Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        SectionCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Theme', style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 10),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: Icon(Icons.light_mode_outlined, size: 18),
                    label: Text('Light'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: Icon(Icons.dark_mode_outlined, size: 18),
                    label: Text('Dark'),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: Icon(Icons.brightness_auto_outlined, size: 18),
                    label: Text('System'),
                  ),
                ],
                selected: {settings.themeMode},
                onSelectionChanged: (selection) {
                  ref
                      .read(settingsProvider.notifier)
                      .setThemeMode(selection.first);
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Challenge Configuration
        Text('Challenge', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        SectionCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.calendar_today_outlined),
                title: const Text('Start date'),
                subtitle: Text(
                  AppFormatters.formatDate(challenge.config.startDate),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colors.mutedText,
                ),
                onTap: () => _pickStartDate(context, ref),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.tune_rounded),
                title: const Text('Maximum amount'),
                subtitle: Text(
                  'Rs ${challenge.config.maxAmount}  •  Goal ${AppFormatters.formatRupees(challenge.goal)}',
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: colors.mutedText,
                ),
                onTap: () => _editMaxAmount(context, ref),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Daily Reminder (Android only)
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...[
          Text('Daily Reminder', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Daily reminder'),
                  subtitle: Text(
                    settings.reminderEnabled
                        ? 'Scheduled for ${settings.reminderTime.format(context)}'
                        : 'Off',
                  ),
                  value: settings.reminderEnabled,
                  activeThumbColor: colors.accent,
                  onChanged: (enabled) async {
                    await ref
                        .read(settingsProvider.notifier)
                        .setReminder(enabled: enabled);
                    if (enabled) {
                      await NotificationService.instance.scheduleDailyReminder(
                        hour: settings.reminderHour,
                        minute: settings.reminderMinute,
                      );
                    } else {
                      await NotificationService.instance.cancelDailyReminder();
                    }
                  },
                ),
                if (settings.reminderEnabled) ...[
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.access_time_rounded),
                    title: const Text('Reminder time'),
                    subtitle: Text(settings.reminderTime.format(context)),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: colors.mutedText,
                    ),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: context,
                        initialTime: settings.reminderTime,
                      );
                      if (picked != null) {
                        await ref.read(settingsProvider.notifier).setReminder(
                              enabled: true,
                              hour: picked.hour,
                              minute: picked.minute,
                            );
                        await NotificationService.instance
                            .scheduleDailyReminder(
                          hour: picked.hour,
                          minute: picked.minute,
                        );
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
        ],

        // Optional Google Drive Sync (Web)
        if (kIsWeb) ...[
          Text(
            'Google Drive Sync (Optional)',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          _GoogleDriveSyncCard(sync: sync),
          const SizedBox(height: 20),
        ],

        // Backup & Reset
        Text('Backup & Data', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        SectionCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.upload_file_outlined),
                title: const Text('Export JSON backup'),
                subtitle: Text(
                  kIsWeb
                      ? 'Download your challenge data as a .json file'
                      : 'Save or share your challenge data',
                ),
                onTap: () => _exportBackup(context, ref),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.download_outlined),
                title: const Text('Import JSON backup'),
                subtitle: const Text('Restore from a previously exported file'),
                onTap: () => _importBackup(context, ref),
              ),
              const Divider(),
              ListTile(
                leading: Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                title: Text(
                  'Reset all data',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text('Clear all saved tiles and restart'),
                onTap: () => _confirmResetAll(context, ref),
              ),
            ],
          ),
        ),

        // Legal & Home links (Web)
        if (kIsWeb) ...[
          const SizedBox(height: 20),
          Text('About & Legal', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.home_outlined),
                  title: const Text('Gullak Home Page'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => openRelativePage('../home.html'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: const Text('Privacy Policy'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => openRelativePage('../privacy.html'),
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.description_outlined),
                  title: const Text('Terms of Service'),
                  trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                  onTap: () => openRelativePage('../terms.html'),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pickStartDate(BuildContext context, WidgetRef ref) async {
    final current = ref.read(challengeProvider).config;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.startDate,
      firstDate: DateTime(2015),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      await ref.read(challengeProvider.notifier).updateConfig(
            startDate: picked,
            maxAmount: current.maxAmount,
          );
    }
  }

  Future<void> _editMaxAmount(BuildContext context, WidgetRef ref) async {
    final state = ref.read(challengeProvider);
    final controller =
        TextEditingController(text: '${state.config.maxAmount}');
    String? errorText;

    final newMax = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Maximum amount'),
              content: TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Number of tiles (1–10000)',
                  prefixText: 'Rs ',
                  errorText: errorText,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final parsed = int.tryParse(controller.text.trim());
                    if (parsed == null || parsed < 1 || parsed > 10000) {
                      setDialogState(() {
                        errorText = 'Enter a number between 1 and 10000';
                      });
                      return;
                    }
                    Navigator.of(context).pop(parsed);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
    controller.dispose();

    if (newMax == null || newMax == state.config.maxAmount) return;

    final orphaned = state.entriesByAmount.values
        .where((e) => e.amount > newMax)
        .toList();
    if (orphaned.isNotEmpty && context.mounted) {
      final orphanedSum = orphaned.fold<int>(0, (s, e) => s + e.amount);
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Remove completed tiles?'),
          content: Text(
            'Lowering the maximum to Rs $newMax will remove ${orphaned.length} already-saved tile(s) totaling ${AppFormatters.formatRupees(orphanedSum)}. Do you want to continue?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (proceed != true) return;
    }

    await ref.read(challengeProvider.notifier).updateConfig(
          startDate: state.config.startDate,
          maxAmount: newMax,
        );
  }

  Future<void> _exportBackup(BuildContext context, WidgetRef ref) async {
    try {
      final state = ref.read(challengeProvider);
      final repo = ref.read(challengeRepositoryProvider);
      final jsonStr = repo.exportBackupJson(
        state.config,
        state.entriesByAmount.values,
      );

      final now = DateTime.now();
      final stamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      await BackupIo.exportJsonFile(
        fileName: 'savings_challenge_backup_$stamp.json',
        jsonContent: jsonStr,
        subject: 'Gullak Backup ($stamp)',
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              kIsWeb
                  ? 'Backup JSON downloaded.'
                  : 'Backup exported. Note: goal photo is not included in JSON backups.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  Future<void> _importBackup(BuildContext context, WidgetRef ref) async {
    try {
      final rawJson = await BackupIo.pickAndReadJsonFile();
      if (rawJson == null) return;

      final repo = ref.read(challengeRepositoryProvider);
      final parsed = repo.parseBackupJson(rawJson);
      final importedTotal =
          parsed.entries.fold<int>(0, (s, e) => s + e.amount);

      if (!context.mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Restore backup?'),
          content: Text(
            'This will replace your current progress with ${parsed.entries.length} tile(s) totaling ${AppFormatters.formatRupees(importedTotal)}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );

      if (confirm == true) {
        await ref.read(challengeProvider.notifier).importBackup(parsed);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Backup restored successfully')),
          );
        }
      }
    } on FormatException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid backup: ${e.message}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    }
  }

  Future<void> _confirmResetAll(BuildContext context, WidgetRef ref) async {
    final state = ref.read(challengeProvider);
    final first = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reset all data?'),
        content: const Text(
          'This will clear every completed tile and reset your start date to today.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (first != true || !context.mounted) return;

    final second = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Final confirmation'),
        content: Text(
          'Permanently erase ${state.tilesDoneCount} saved tile(s) (${AppFormatters.formatRupees(state.totalSaved)})? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep data'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Reset everything'),
          ),
        ],
      ),
    );

    if (second == true) {
      await ref.read(challengeProvider.notifier).resetAll();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All challenge data has been reset')),
        );
      }
    }
  }
}

class _GoogleDriveSyncCard extends ConsumerWidget {
  const _GoogleDriveSyncCard({required this.sync});

  final SyncState sync;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;

    if (!sync.isSignedIn) {
      return SectionCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Sign in to back up and sync your savings privately to your own Google Drive app folder.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            if (sync.errorMessage != null) ...[
              Text(
                sync.errorMessage!,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 10),
            ],
            OutlinedButton.icon(
              onPressed: sync.isSyncing
                  ? null
                  : () => ref.read(syncProvider.notifier).signInAndSync(
                        askMoveGuestData: (email, count) =>
                            _askMoveGuestDialog(context, email, count),
                      ),
              icon: const Icon(Icons.login_rounded, size: 18),
              label: Text(
                sync.isSyncing ? 'Signing in...' : 'Sign in with Google',
              ),
            ),
          ],
        ),
      );
    }

    final account = sync.account!;
    final lastSyncText = sync.lastSyncAt != null
        ? 'Last synced ${AppFormatters.formatDate(sync.lastSyncAt!)} at ${AppFormatters.formatTime(sync.lastSyncAt!)}'
        : 'Not synced yet';

    return SectionCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          ListTile(
            leading: Icon(Icons.cloud_done_outlined, color: colors.accent),
            title: Text(account.email),
            subtitle: Text(
              sync.errorMessage ??
                  (!sync.syncEnabled
                      ? 'Sync is turned off'
                      : sync.pendingSync
                          ? '$lastSyncText • Pending offline changes'
                          : lastSyncText),
              style: sync.errorMessage != null
                  ? TextStyle(color: Theme.of(context).colorScheme.error)
                  : null,
            ),
          ),
          const Divider(),
          SwitchListTile(
            secondary: const Icon(Icons.sync_rounded),
            title: const Text('Auto-sync to Google Drive'),
            value: sync.syncEnabled,
            activeThumbColor: colors.accent,
            onChanged: (val) =>
                ref.read(syncProvider.notifier).setSyncEnabled(val),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (sync.needsReconnect || !sync.hasLiveToken)
                  FilledButton.icon(
                    onPressed: sync.isSyncing
                        ? null
                        : () => ref.read(syncProvider.notifier).reconnect(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Reconnect'),
                  )
                else
                  OutlinedButton.icon(
                    onPressed: sync.isSyncing
                        ? null
                        : () => ref.read(syncProvider.notifier).syncNow(),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: Text(sync.isSyncing ? 'Syncing...' : 'Sync now'),
                  ),
                OutlinedButton(
                  onPressed: sync.isSyncing
                      ? null
                      : () => _confirmSignOut(
                            context,
                            ref,
                            revokeGoogleAccess: false,
                          ),
                  child: const Text('Sign out'),
                ),
                OutlinedButton(
                  onPressed: sync.isSyncing
                      ? null
                      : () => _confirmSignOut(
                            context,
                            ref,
                            revokeGoogleAccess: true,
                          ),
                  child: const Text('Disconnect Google'),
                ),
                TextButton(
                  onPressed: sync.isSyncing
                      ? null
                      : () => _confirmDeleteDriveData(context, ref),
                  child: Text(
                    'Delete my Drive data',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<bool?> _askMoveGuestDialog(
    BuildContext context,
    String email,
    int guestCount,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Move guest data?'),
        content: Text(
          'You have $guestCount saved tile(s) as a guest on this device. Move them into $email?',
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
            child: const Text('Move to account'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSignOut(
    BuildContext context,
    WidgetRef ref, {
    required bool revokeGoogleAccess,
  }) async {
    bool removeLocalData = false;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            revokeGoogleAccess ? 'Disconnect Google?' : 'Sign out?',
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                revokeGoogleAccess
                    ? 'Revokes Google Drive access for this app and returns to guest mode.'
                    : 'Returns to guest mode. Your Google Drive backup stays safe.',
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: removeLocalData,
                onChanged: (v) =>
                    setDialogState(() => removeLocalData = v ?? false),
                title: const Text("Remove this account's data from this device"),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(revokeGoogleAccess ? 'Disconnect' : 'Sign out'),
            ),
          ],
        ),
      ),
    );

    if (proceed == true) {
      await ref.read(syncProvider.notifier).signOut(
            removeLocalAccountData: removeLocalData,
            revokeGoogleAccess: revokeGoogleAccess,
          );
    }
  }

  Future<void> _confirmDeleteDriveData(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete my Drive data?'),
        content: const Text(
          'This permanently deletes your backup file from Google Drive and turns sync off so it will not be re-uploaded. Your local data on this device stays untouched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete Drive data'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await ref.read(syncProvider.notifier).deleteDriveData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Drive backup deleted and sync turned off.'),
          ),
        );
      }
    }
  }
}
