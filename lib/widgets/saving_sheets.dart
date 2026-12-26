import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/date_utils.dart';
import '../core/utils/formatters.dart';
import '../data/models/saving_entry.dart';
import '../data/providers/challenge_provider.dart';

/// Shows a snackbar with an Undo action after marking tile(s).
void showMarkedUndoSnackBar(
  BuildContext context,
  WidgetRef ref,
  List<SavingEntry> added,
) {
  if (added.isEmpty || !context.mounted) return;
  final total = added.fold<int>(0, (s, e) => s + e.amount);
  final label = added.length == 1
      ? 'Saved ${AppFormatters.formatRupees(total)}'
      : 'Saved ${added.length} tiles (${AppFormatters.formatRupees(total)})';

  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(label),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          HapticFeedback.lightImpact();
          ref
              .read(challengeProvider.notifier)
              .unmarkTiles(added.map((e) => e.amount));
        },
      ),
    ),
  );
}

/// Bottom sheet to confirm marking one or more pending tiles with date, payment place & note.
Future<bool> showMarkTilesSheet(
  BuildContext context,
  WidgetRef ref, {
  required List<int> amounts,
  DateTime? initialDate,
}) async {
  if (amounts.isEmpty) return false;
  final sorted = List<int>.from(amounts)..sort();
  final total = sorted.fold<int>(0, (s, a) => s + a);
  final now = DateTime.now();
  var selectedDate = initialDate != null
      ? ChallengeDateUtils.normalize(initialDate)
      : ChallengeDateUtils.normalize(now);
  if (ChallengeDateUtils.isFutureDate(selectedDate, today: now)) {
    selectedDate = ChallengeDateUtils.normalize(now);
  }
  var selectedPlace = PaymentPlace.cash;

  final noteController = TextEditingController();
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final colors = context.appColors;
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    sorted.length == 1
                        ? 'Save ${AppFormatters.formatRupees(total)}'
                        : 'Save ${sorted.length} tiles',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (sorted.length > 1) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Total: ${AppFormatters.formatRupees(total)}  •  ${sorted.map((a) => 'Rs $a').take(6).join(', ')}${sorted.length > 6 ? '…' : ''}',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: colors.mutedText),
                    ),
                  ],
                  const SizedBox(height: 16),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2015),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setModalState(() {
                          selectedDate = ChallengeDateUtils.normalize(picked);
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: colors.secondarySurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: colors.mutedText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Date: ${AppFormatters.formatDate(selectedDate)}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            'Change',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(color: colors.accent),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Payment place',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  _PaymentPlaceSelector(
                    selected: selectedPlace,
                    onSelected: (place) {
                      setModalState(() => selectedPlace = place);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      hintText: 'e.g. Skipped coffee today',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop(true),
                          child: Text(
                            'Mark ${AppFormatters.formatRupees(total)}',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  final note = noteController.text;
  noteController.dispose();

  if (confirmed == true) {
    HapticFeedback.lightImpact();
    final nowTime = DateTime.now();
    final isToday = ChallengeDateUtils.calendarDaysBetween(
          selectedDate,
          nowTime,
        ) ==
        0;
    final savedAt = isToday
        ? nowTime
        : DateTime(selectedDate.year, selectedDate.month, selectedDate.day, 12);

    final added = await ref.read(challengeProvider.notifier).markTiles(
          sorted,
          savedAt: savedAt,
          note: note,
          paymentPlace: selectedPlace,
        );
    if (context.mounted) {
      showMarkedUndoSnackBar(context, ref, added);
    }
    return added.isNotEmpty;
  }
  return false;
}

/// Bottom sheet to view, edit, or undo an already completed tile.
Future<void> showEntryDetailSheet(
  BuildContext context,
  WidgetRef ref,
  SavingEntry entry,
) async {
  var selectedDate = ChallengeDateUtils.normalize(entry.savedAt);
  var selectedPlace = entry.paymentPlace;
  final noteController = TextEditingController(text: entry.note ?? '');

  final action = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setModalState) {
          final colors = context.appColors;
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;

          return Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: colors.accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Saved',
                          style: Theme.of(context)
                              .textTheme
                              .labelMedium
                              ?.copyWith(color: colors.accent),
                        ),
                      ),
                      const Spacer(),
                      Text(
                        AppFormatters.formatTime(entry.savedAt),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    AppFormatters.formatRupees(entry.amount),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                  const SizedBox(height: 16),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: selectedDate,
                        firstDate: DateTime(2015),
                        lastDate: DateTime.now(),
                      );
                      if (picked != null) {
                        setModalState(() {
                          selectedDate = ChallengeDateUtils.normalize(picked);
                        });
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: colors.secondarySurface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: colors.border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: colors.mutedText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Date: ${AppFormatters.formatDate(selectedDate)}',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            'Edit',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(color: colors.accent),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Payment place',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 8),
                  _PaymentPlaceSelector(
                    selected: selectedPlace,
                    onSelected: (place) {
                      setModalState(() => selectedPlace = place);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteController,
                    textCapitalization: TextCapitalization.sentences,
                    maxLength: 100,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.of(context).pop('undo'),
                          icon: const Icon(Icons.undo_rounded, size: 18),
                          label: const Text('Undo tile'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(context).pop('save'),
                          child: const Text('Save changes'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );

  final updatedNote = noteController.text;
  noteController.dispose();

  if (action == 'undo') {
    HapticFeedback.lightImpact();
    final removed =
        await ref.read(challengeProvider.notifier).unmarkTiles([entry.amount]);
    if (context.mounted && removed.isNotEmpty) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Removed ${AppFormatters.formatRupees(entry.amount)}'),
          action: SnackBarAction(
            label: 'Restore',
            onPressed: () {
              ref.read(challengeProvider.notifier).restoreEntries(removed);
            },
          ),
        ),
      );
    }
  } else if (action == 'save') {
    final newSavedAt = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
      entry.savedAt.hour,
      entry.savedAt.minute,
    );
    await ref.read(challengeProvider.notifier).updateEntry(
          entry.amount,
          savedAt: newSavedAt,
          note: updatedNote,
          paymentPlace: selectedPlace,
        );
  }
}

class _PaymentPlaceSelector extends StatelessWidget {
  const _PaymentPlaceSelector({
    required this.selected,
    required this.onSelected,
  });

  final PaymentPlace selected;
  final ValueChanged<PaymentPlace> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: PaymentPlace.values.map((place) {
        final isSelected = place == selected;
        return ChoiceChip(
          label: Text(place.label),
          selected: isSelected,
          onSelected: (_) => onSelected(place),
          selectedColor: colors.accent.withValues(alpha: 0.16),
          side: BorderSide(
            color: isSelected ? colors.accent : colors.border,
          ),
          labelStyle: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: isSelected ? colors.accent : colors.mainText,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
              ),
        );
      }).toList(),
    );
  }
}
