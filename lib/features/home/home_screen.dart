import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/services/goal_photo_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/formatters.dart';
import '../../data/providers/challenge_provider.dart';
import '../../widgets/animated_counter.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/goal_edit_sheet.dart';
import '../../widgets/goal_photo_preview.dart';
import '../../widgets/have_amount_sheet.dart';
import '../../widgets/saving_sheets.dart';
import '../../widgets/section_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.onOpenTiles});

  final VoidCallback onOpenTiles;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(challengeProvider);
    final colors = context.appColors;
    final streaks = state.streaks();
    final suggested = state.suggestedTile();
    final dayNum = ChallengeDateUtils.challengeDayNumber(state.config.startDate);
    final recent = state.entriesSortedDesc.take(5).toList();
    final pct = (state.progress * 100).toStringAsFixed(1);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Goal card (optional name, photo & progress)
        _GoalCard(
          goalName: state.config.goalName,
          goalPhotoFileName: state.config.goalPhotoFileName,
          totalSaved: state.totalSaved,
          effectiveGoal: state.effectiveGoal,
          progress: state.progress,
          onTap: () => showGoalEditSheet(context, ref),
        ),
        const SizedBox(height: 12),

        // Hero progress card
        SectionCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Total Saved',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: AnimatedRupeeText(
                  value: state.totalSaved,
                  style: AppTheme.heroNumberStyle(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'of ${AppFormatters.formatRupees(state.effectiveGoal)}',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: colors.mutedText),
              ),
              const SizedBox(height: 16),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: state.progress),
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: value,
                      minHeight: 10,
                      backgroundColor: colors.secondarySurface,
                      valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '$pct% complete',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    dayNum >= 1
                        ? 'Day $dayNum'
                        : 'Starts ${AppFormatters.formatShortDate(state.config.startDate)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 2x2 summary stat cards
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Remaining',
                value: AppFormatters.formatRupees(state.remainingAmount),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Tiles Done',
                value: '${state.tilesDoneCount} / ${state.config.maxAmount}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StatCard(
                label: 'Current Streak',
                value:
                    '${streaks.current} ${streaks.current == 1 ? 'day' : 'days'}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Best Streak',
                value: '${streaks.best} ${streaks.best == 1 ? 'day' : 'days'}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Today's suggestion card
        SectionCard(
          backgroundColor: colors.surface,
          child: suggested == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Challenge Complete!',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'You saved all ${state.config.maxAmount} tiles for a total of ${AppFormatters.formatRupees(state.goal)}.',
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: colors.mutedText),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          "Today's Suggestion",
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const Spacer(),
                        if (dayNum == suggested)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: colors.accent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Day $dayNum',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: colors.accent),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppFormatters.formatRupees(suggested),
                      style: Theme.of(context).textTheme.displaySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dayNum == suggested
                          ? 'Matches today\'s challenge day number.'
                          : 'Smallest unmarked tile available.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => showMarkTilesSheet(
                          context,
                          ref,
                          amounts: [suggested],
                        ),
                        icon: const Icon(Icons.check_rounded, size: 18),
                        label: const Text('Mark as saved'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => showHaveAmountSheet(context, ref),
                        icon: const Icon(Icons.auto_awesome_outlined, size: 18),
                        label: const Text('I have Rs X'),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onOpenTiles,
                            child: const Text('Pick another amount'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () {
                              final pending = state.pendingAmounts;
                              if (pending.isEmpty) return;
                              final pick =
                                  pending[Random().nextInt(pending.length)];
                              showMarkTilesSheet(
                                context,
                                ref,
                                amounts: [pick],
                              );
                            },
                            icon: const Icon(Icons.shuffle_rounded, size: 17),
                            label: const Text('Surprise me'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 20),

        // Recent entries
        Text(
          'Recent Entries',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 10),
        if (recent.isEmpty)
          const SectionCard(
            child: EmptyStateView(
              icon: Icons.savings_outlined,
              title: 'No savings recorded yet',
              subtitle:
                  'Mark today\'s suggestion or tap any tile to start your challenge.',
            ),
          )
        else
          SectionCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recent.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, index) {
                final entry = recent[index];
                final parts = <String>[
                  AppFormatters.formatDate(entry.savedAt),
                  entry.paymentPlace.label,
                  if (entry.note != null) entry.note!,
                ];
                return ListTile(
                  onTap: () => showEntryDetailSheet(context, ref, entry),
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: colors.accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      color: colors.accent,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    AppFormatters.formatRupees(entry.amount),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: Text(
                    parts.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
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
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goalName,
    required this.goalPhotoFileName,
    required this.totalSaved,
    required this.effectiveGoal,
    required this.progress,
    required this.onTap,
  });

  final String? goalName;
  final String? goalPhotoFileName;
  final int totalSaved;
  final int effectiveGoal;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final hasName = goalName != null && goalName!.trim().isNotEmpty;
    final pct = (progress * 100).toStringAsFixed(0);

    return SectionCard(
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Row(
        children: [
          if (!kIsWeb) ...[
            FutureBuilder<String?>(
              future: GoalPhotoService.resolvePhotoPath(goalPhotoFileName),
              builder: (context, snapshot) {
                return Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: colors.secondarySurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.border),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: GoalPhotoPreview(
                    photoPath: snapshot.data,
                    fallbackIcon: Icons.flag_outlined,
                    iconColor: colors.accent,
                  ),
                );
              },
            ),
            const SizedBox(width: 14),
          ] else ...[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colors.secondarySurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colors.border),
              ),
              child: Icon(Icons.flag_outlined, color: colors.accent, size: 20),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hasName ? goalName! : 'Set a savings goal',
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  hasName
                      ? '${AppFormatters.formatRupees(totalSaved)} of ${AppFormatters.formatRupees(effectiveGoal)} ($pct%)'
                      : 'Tap to add a goal name, target & photo',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 5,
                    backgroundColor: colors.secondarySurface,
                    valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(Icons.edit_outlined, size: 18, color: colors.mutedText),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ],
      ),
    );
  }
}
