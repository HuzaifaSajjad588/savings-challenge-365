import 'dart:math';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/formatters.dart';
import '../../data/models/saving_entry.dart';
import '../../data/providers/challenge_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/section_card.dart';

class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(challengeProvider);
    final colors = context.appColors;

    if (state.entriesByAmount.isEmpty) {
      return const EmptyStateView(
        icon: Icons.show_chart_rounded,
        title: 'No trend data yet',
        subtitle:
            'Mark your first saving tile to see your progress curve, monthly bars, and projected finish date.',
      );
    }

    final now = DateTime.now();
    final rawDayNum = ChallengeDateUtils.challengeDayNumber(
      state.config.startDate,
      today: now,
    );
    final clampedPlanDay = rawDayNum.clamp(0, state.config.maxAmount);
    final onPlanTotal = clampedPlanDay * (clampedPlanDay + 1) ~/ 2;
    final planDiff = state.totalSaved - onPlanTotal;

    // Daily totals map
    final entriesByDay = state.entriesByDay;
    DateTime? highestDay;
    int highestDayTotal = 0;
    for (final entry in entriesByDay.entries) {
      final sum = entry.value.fold<int>(0, (s, e) => s + e.amount);
      if (sum > highestDayTotal) {
        highestDayTotal = sum;
        highestDay = entry.key;
      }
    }

    final activeDays = entriesByDay.length;
    final avgPerActiveDay =
        activeDays == 0 ? 0 : (state.totalSaved / activeDays).round();

    // Projected finish date based on pace since startDate (or first entry).
    final elapsedDays = max(1, rawDayNum);
    final String projectedText;
    if (state.remainingAmount == 0) {
      projectedText = 'Completed!';
    } else {
      final dailyPace = state.totalSaved / elapsedDays;
      if (dailyPace <= 0) {
        projectedText = '—';
      } else {
        final daysRemaining = (state.remainingAmount / dailyPace).ceil();
        if (daysRemaining > 3650) {
          projectedText = '> 10 years at current pace';
        } else {
          final finish =
              ChallengeDateUtils.normalize(now).add(Duration(days: daysRemaining));
          projectedText = AppFormatters.formatDate(finish);
        }
      }
    }

    // Build cumulative line chart spots (actual vs on-plan).
    final lineData = _buildCumulativeSeries(state, now);

    // Build monthly bar chart data.
    final monthlyData = _buildMonthlyTotals(state);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        // Ahead / behind plan banner
        SectionCard(
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  planDiff >= 0
                      ? Icons.trending_up_rounded
                      : Icons.trending_down_rounded,
                  color: colors.accent,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      planDiff > 0
                          ? 'Ahead of plan by ${AppFormatters.formatRupees(planDiff)}'
                          : planDiff < 0
                              ? 'Behind plan by ${AppFormatters.formatRupees(planDiff.abs())}'
                              : 'Right on plan',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Day $clampedPlanDay target: ${AppFormatters.formatRupees(onPlanTotal)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Cumulative Line Chart
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Cumulative Progress',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Actual total saved vs. on-plan curve',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 210,
                child: LineChart(
                  LineChartData(
                    minX: 1,
                    maxX: lineData.maxX.toDouble(),
                    minY: 0,
                    maxY: lineData.maxY * 1.1,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: colors.border,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 44,
                          getTitlesWidget: (value, meta) {
                            if (value == meta.max) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              AppFormatters.formatCompactAmount(value.toInt()),
                              style: Theme.of(context).textTheme.labelSmall,
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          interval: max(1, (lineData.maxX / 4).floorToDouble()),
                          getTitlesWidget: (value, _) => Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'D${value.toInt()}',
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                        ),
                      ),
                    ),
                    lineTouchData: LineTouchData(
                      touchTooltipData: LineTouchTooltipData(
                        getTooltipColor: (_) => colors.surface,
                        getTooltipItems: (spots) {
                          return spots.map((spot) {
                            final isActual = spot.barIndex == 1;
                            return LineTooltipItem(
                              '${isActual ? 'Actual' : 'Plan'}: ${AppFormatters.formatRupees(spot.y.toInt())}',
                              TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isActual ? colors.accent : colors.mutedText,
                              ),
                            );
                          }).toList();
                        },
                      ),
                    ),
                    lineBarsData: [
                      // On-plan line
                      LineChartBarData(
                        spots: lineData.planSpots,
                        isCurved: true,
                        color: colors.mutedText.withValues(alpha: 0.7),
                        barWidth: 2,
                        dashArray: [6, 4],
                        dotData: const FlDotData(show: false),
                      ),
                      // Actual line
                      LineChartBarData(
                        spots: lineData.actualSpots,
                        isCurved: false,
                        color: colors.accent,
                        barWidth: 2.5,
                        dotData: FlDotData(
                          show: lineData.actualSpots.length <= 20,
                        ),
                        belowBarData: BarAreaData(
                          show: true,
                          color: colors.accent.withValues(alpha: 0.08),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _LegendItem(
                    color: colors.accent,
                    label: 'Actual saved',
                  ),
                  const SizedBox(width: 16),
                  _LegendItem(
                    color: colors.mutedText,
                    label: 'On-plan',
                    dashed: true,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Monthly Bar Chart
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Monthly Savings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Total saved per month',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 190,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY: monthlyData.maxY * 1.15,
                    gridData: FlGridData(
                      show: true,
                      drawVerticalLine: false,
                      getDrawingHorizontalLine: (_) => FlLine(
                        color: colors.border,
                        strokeWidth: 1,
                      ),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 44,
                          getTitlesWidget: (value, meta) {
                            if (value == meta.max) {
                              return const SizedBox.shrink();
                            }
                            return Text(
                              AppFormatters.formatCompactAmount(value.toInt()),
                              style: Theme.of(context).textTheme.labelSmall,
                            );
                          },
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          getTitlesWidget: (value, _) {
                            final idx = value.toInt();
                            if (idx < 0 || idx >= monthlyData.months.length) {
                              return const SizedBox.shrink();
                            }
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                AppFormatters.formatShortMonth(
                                  monthlyData.months[idx].month,
                                ),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => colors.surface,
                        getTooltipItem: (group, _, rod, _) {
                          final m = monthlyData.months[group.x];
                          return BarTooltipItem(
                            '${AppFormatters.formatMonthYear(m.month)}\n${AppFormatters.formatRupees(m.total)}',
                            TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: colors.mainText,
                            ),
                          );
                        },
                      ),
                    ),
                    barGroups: [
                      for (int i = 0; i < monthlyData.months.length; i++)
                        BarChartGroupData(
                          x: i,
                          barRods: [
                            BarChartRodData(
                              toY: monthlyData.months[i].total.toDouble(),
                              color: colors.accent,
                              width: 20,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(6),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Key insights
        Row(
          children: [
            Expanded(
              child: SectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Highest Day',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppFormatters.formatRupees(highestDayTotal),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (highestDay != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        AppFormatters.formatDate(highestDay),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SectionCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Avg / Active Day',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppFormatters.formatRupees(avgPerActiveDay),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$activeDays active ${activeDays == 1 ? 'day' : 'days'}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SectionCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(Icons.flag_outlined, color: colors.accent, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Projected Finish Date',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      projectedText,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Payment place totals (shown on Trends only)
        SectionCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'By Payment Place',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Where your savings are stored',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              ...PaymentPlace.values.map((place) {
                final amount = state.totalsByPaymentPlace[place] ?? 0;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          place.label,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                      Text(
                        AppFormatters.formatRupees(amount),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  ({List<FlSpot> planSpots, List<FlSpot> actualSpots, int maxX, double maxY})
      _buildCumulativeSeries(ChallengeState state, DateTime now) {
    final start = state.config.startDate;
    final dayToday =
        ChallengeDateUtils.challengeDayNumber(start, today: now);

    // Map each entry to its challenge day (clamped >= 1 so pre-start entries count on Day 1).
    final dailySums = <int, int>{};
    int lastEntryDay = 1;
    for (final entry in state.entriesByAmount.values) {
      final d = max(
        1,
        ChallengeDateUtils.challengeDayNumber(start, today: entry.savedAt),
      );
      dailySums[d] = (dailySums[d] ?? 0) + entry.amount;
      if (d > lastEntryDay) lastEntryDay = d;
    }

    final maxX = max(dayToday, lastEntryDay).clamp(7, state.config.maxAmount);

    // Precompute cumulative actuals for 1..maxX.
    final cumulativeActual = List<int>.filled(maxX + 1, 0);
    int running = 0;
    for (int d = 1; d <= maxX; d++) {
      running += dailySums[d] ?? 0;
      cumulativeActual[d] = running;
    }

    // Sample up to ~45 points for crisp rendering on long ranges.
    final step = max(1, (maxX / 45).ceil());
    final planSpots = <FlSpot>[];
    final actualSpots = <FlSpot>[];
    double maxY = 100;

    for (int d = 1; d <= maxX; d += step) {
      final planY = (d * (d + 1) / 2);
      final actualY = cumulativeActual[d].toDouble();
      planSpots.add(FlSpot(d.toDouble(), planY));
      actualSpots.add(FlSpot(d.toDouble(), actualY));
      maxY = max(maxY, max(planY, actualY));
    }

    if (planSpots.last.x != maxX.toDouble()) {
      final planY = (maxX * (maxX + 1) / 2);
      final actualY = cumulativeActual[maxX].toDouble();
      planSpots.add(FlSpot(maxX.toDouble(), planY));
      actualSpots.add(FlSpot(maxX.toDouble(), actualY));
      maxY = max(maxY, max(planY, actualY));
    }

    return (
      planSpots: planSpots,
      actualSpots: actualSpots,
      maxX: maxX,
      maxY: maxY,
    );
  }

  ({List<({DateTime month, int total})> months, double maxY})
      _buildMonthlyTotals(ChallengeState state) {
    final map = <DateTime, int>{};
    for (final entry in state.entriesByAmount.values) {
      final key = DateTime(entry.savedAt.year, entry.savedAt.month, 1);
      map[key] = (map[key] ?? 0) + entry.amount;
    }
    final sortedKeys = map.keys.toList()..sort();
    // Keep last 8 months so bar labels remain legible on small phones.
    final recentKeys = sortedKeys.length > 8
        ? sortedKeys.sublist(sortedKeys.length - 8)
        : sortedKeys;

    final months = [
      for (final k in recentKeys) (month: k, total: map[k]!),
    ];
    final maxY = months.fold<double>(
      100,
      (m, item) => max(m, item.total.toDouble()),
    );
    return (months: months, maxY: maxY);
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    this.dashed = false,
  });

  final Color color;
  final String label;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 3,
          decoration: BoxDecoration(
            color: dashed ? color.withValues(alpha: 0.7) : color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
