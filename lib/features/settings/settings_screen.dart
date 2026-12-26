import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/challenge_provider.dart';
import '../../data/providers/settings_provider.dart';
import '../../widgets/section_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final challenge = ref.watch(challengeProvider);
    final settings = ref.watch(settingsProvider);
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

        // Daily Reminder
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
                      await NotificationService.instance.scheduleDailyReminder(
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
                subtitle: const Text('Save or share your challenge data'),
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

    // Warn if lowering maxAmount would remove already-done tiles.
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

      final dir = await getTemporaryDirectory();
      final now = DateTime.now();
      final stamp =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final file = File('${dir.path}/savings_challenge_backup_$stamp.json');
      await file.writeAsString(jsonStr, flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path)],
          subject: '365 Savings Challenge Backup ($stamp)',
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Backup exported. Note: goal photo is not included in JSON backups.',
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
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (files.isEmpty) return;

      final file = files.first;
      if (file.path == null) {
        throw const FormatException('Could not read the selected file.');
      }
      final rawJson = await File(file.path!).readAsString();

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
