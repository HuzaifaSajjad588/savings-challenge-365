import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/saving_entry.dart';
import '../../data/providers/challenge_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/saving_sheets.dart';
import '../../widgets/section_card.dart';

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late DateTime _displayedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _displayedMonth = DateTime(now.year, now.month, 1);
  }

  void _changeMonth(int delta) {
    setState(() {
      _displayedMonth = DateTime(
        _displayedMonth.year,
        _displayedMonth.month + delta,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(challengeProvider);
    final colors = context.appColors;
    final entriesByDay = state.entriesByDay;
    final now = DateTime.now();
    final currentMonthStart = DateTime(now.year, now.month, 1);
    final canGoNext = _displayedMonth.isBefore(currentMonthStart);

    // Calculate monthly stats & max daily total for intensity shading.
    final daysInMonth = DateUtils.getDaysInMonth(
      _displayedMonth.year,
      _displayedMonth.month,
    );
    int monthTotal = 0;
    int activeDays = 0;
    int maxDayTotal = 1;

    for (int d = 1; d <= daysInMonth; d++) {
      final day = DateTime(_displayedMonth.year, _displayedMonth.month, d);
      final dayEntries = entriesByDay[day];
      if (dayEntries != null && dayEntries.isNotEmpty) {
        final sum = dayEntries.fold<int>(0, (s, e) => s + e.amount);
        monthTotal += sum;
        activeDays++;
        if (sum > maxDayTotal) maxDayTotal = sum;
      }
    }

    // Monday = 1 .. Sunday = 7 -> leading empty cells (0..6)
    final firstWeekdayOffset = _displayedMonth.weekday - 1;
    final totalCells = firstWeekdayOffset + daysInMonth;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Month summary card
        SectionCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppFormatters.formatMonthYear(_displayedMonth),
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      AppFormatters.formatRupees(monthTotal),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colors.secondarySurface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.border),
                ),
                child: Text(
                  '$activeDays active ${activeDays == 1 ? 'day' : 'days'}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Calendar grid card
        SectionCard(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              // Month header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    onPressed: () => _changeMonth(-1),
                    icon: const Icon(Icons.chevron_left_rounded),
                    tooltip: 'Previous month',
                  ),
                  Text(
                    AppFormatters.formatMonthYear(_displayedMonth),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  IconButton(
                    onPressed: canGoNext ? () => _changeMonth(1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                    tooltip: 'Next month',
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Weekday labels (Mon..Sun)
              Row(
                children: const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                    .map(
                      (label) => Expanded(
                        child: Center(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 8),

              // Days grid
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.88,
                ),
                itemCount: totalCells,
                itemBuilder: (context, index) {
                  if (index < firstWeekdayOffset) {
                    return const SizedBox.shrink();
                  }
                  final dayNumber = index - firstWeekdayOffset + 1;
                  final date = DateTime(
                    _displayedMonth.year,
                    _displayedMonth.month,
                    dayNumber,
                  );
                  final isFuture =
                      ChallengeDateUtils.isFutureDate(date, today: now);
                  final isToday =
                      ChallengeDateUtils.calendarDaysBetween(date, now) == 0;
                  final dayEntries = entriesByDay[date] ?? const <SavingEntry>[];
                  final dayTotal =
                      dayEntries.fold<int>(0, (s, e) => s + e.amount);

                  // Intensity scales from 0.18 to 0.92 based on day's total.
                  final ratio = dayTotal == 0
                      ? 0.0
                      : (dayTotal / maxDayTotal).clamp(0.0, 1.0);
                  final alpha = dayTotal == 0 ? 0.0 : 0.18 + (ratio * 0.74);
                  final highContrast = alpha >= 0.55;

                  return InkWell(
                    onTap: isFuture
                        ? null
                        : () => _openDaySheet(context, date, dayEntries),
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 2,
                      ),
                      decoration: BoxDecoration(
                        color: dayTotal > 0
                            ? colors.accent.withValues(alpha: alpha)
                            : isFuture
                                ? colors.secondarySurface.withValues(alpha: 0.5)
                                : colors.secondarySurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isToday ? colors.accent : colors.border,
                          width: isToday ? 1.5 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$dayNumber',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: highContrast
                                      ? Colors.white
                                      : isFuture
                                          ? colors.mutedText
                                              .withValues(alpha: 0.45)
                                          : colors.mainText,
                                  fontWeight: isToday
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                          ),
                          if (dayTotal > 0) ...[
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                AppFormatters.formatCompactAmount(dayTotal),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: highContrast
                                      ? Colors.white
                                      : colors.accent,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Legend hint
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'Tap any day to view or add savings',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _openDaySheet(
    BuildContext context,
    DateTime date,
    List<SavingEntry> initialEntries,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return Consumer(
          builder: (context, ref, _) {
            final state = ref.watch(challengeProvider);
            final colors = context.appColors;
            final entries = state.entriesByDay[date] ?? const <SavingEntry>[];
            final dayTotal = entries.fold<int>(0, (s, e) => s + e.amount);

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppFormatters.formatDate(date),
                                style:
                                    Theme.of(context).textTheme.headlineSmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                dayTotal > 0
                                    ? 'Saved ${AppFormatters.formatRupees(dayTotal)}'
                                    : 'No savings on this date',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: colors.mutedText),
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          onPressed: state.pendingAmounts.isEmpty
                              ? null
                              : () async {
                                  Navigator.of(context).pop();
                                  await _pickAmountAndMarkForDate(date);
                                },
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (entries.isEmpty)
                      const EmptyStateView(
                        icon: Icons.event_available_outlined,
                        title: 'Nothing saved yet',
                        subtitle: 'Tap Add to record a tile for this day.',
                      )
                    else
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 280),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (context, i) {
                            final entry = entries[i];
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              onTap: () {
                                Navigator.of(context).pop();
                                showEntryDetailSheet(context, ref, entry);
                              },
                              title: Text(
                                AppFormatters.formatRupees(entry.amount),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              subtitle: Text(
                                entry.note != null
                                    ? '${entry.paymentPlace.label} • ${entry.note!}'
                                    : entry.paymentPlace.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: colors.mutedText,
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Lets the user enter or choose a pending amount and mark it for [date].
  Future<void> _pickAmountAndMarkForDate(DateTime date) async {
    final state = ref.read(challengeProvider);
    final pending = state.pendingAmounts;
    if (pending.isEmpty) return;

    final controller = TextEditingController(
      text: '${state.suggestedTile(today: date) ?? pending.first}',
    );
    String? errorText;

    final chosenAmount = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text('Add saving (${AppFormatters.formatShortDate(date)})'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: controller,
                    keyboardType: TextInputType.number,
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Tile amount (1–${state.config.maxAmount})',
                      prefixText: 'Rs ',
                      errorText: errorText,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final parsed = int.tryParse(controller.text.trim());
                    if (parsed == null ||
                        parsed < 1 ||
                        parsed > state.config.maxAmount) {
                      setDialogState(() {
                        errorText =
                            'Enter a number from 1 to ${state.config.maxAmount}';
                      });
                      return;
                    }
                    if (state.isDone(parsed)) {
                      setDialogState(() {
                        errorText = 'Rs $parsed is already saved';
                      });
                      return;
                    }
                    Navigator.of(context).pop(parsed);
                  },
                  child: const Text('Continue'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    if (chosenAmount != null && mounted) {
      await showMarkTilesSheet(
        context,
        ref,
        amounts: [chosenAmount],
        initialDate: date,
      );
    }
  }
}
