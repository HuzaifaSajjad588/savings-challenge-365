import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/goal_photo_service.dart';
import '../../core/utils/date_utils.dart';
import '../models/challenge_config.dart';
import '../models/saving_entry.dart';
import '../repositories/challenge_repository.dart';

/// Overridden in main() with the initialized SharedPreferences instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final challengeRepositoryProvider = Provider<ChallengeRepository>((ref) {
  return ChallengeRepository(ref.watch(sharedPreferencesProvider));
});

/// Immutable snapshot of the challenge state.
/// Note: totalSaved is NEVER stored; it is always derived from [entriesByAmount].
class ChallengeState {
  const ChallengeState({
    required this.config,
    required this.entriesByAmount,
  });

  final ChallengeConfig config;
  final Map<int, SavingEntry> entriesByAmount;

  int get totalSaved =>
      entriesByAmount.values.fold(0, (sum, entry) => sum + entry.amount);

  /// Challenge sum (e.g. Rs 66,795 for 365 tiles).
  int get goal => config.goal;

  /// Custom goal amount if set, otherwise challenge total.
  int get effectiveGoal => config.effectiveGoal;

  int get remainingAmount => (goal - totalSaved).clamp(0, goal);

  int get tilesDoneCount => entriesByAmount.length;

  /// Progress against [effectiveGoal], capped at 100% (1.0).
  double get progress =>
      effectiveGoal == 0 ? 0.0 : (totalSaved / effectiveGoal).clamp(0.0, 1.0);

  bool isDone(int amount) => entriesByAmount.containsKey(amount);

  List<SavingEntry> get entriesSortedDesc {
    final list = entriesByAmount.values.toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

  /// Total saved per payment place (Cash, Easypaisa, JazzCash, Bank).
  Map<PaymentPlace, int> get totalsByPaymentPlace {
    final totals = {
      for (final place in PaymentPlace.values) place: 0,
    };
    for (final entry in entriesByAmount.values) {
      totals[entry.paymentPlace] =
          (totals[entry.paymentPlace] ?? 0) + entry.amount;
    }
    return totals;
  }

  /// Groups entries by normalized calendar date for Calendar & Trends screens.
  Map<DateTime, List<SavingEntry>> get entriesByDay {
    final map = <DateTime, List<SavingEntry>>{};
    for (final entry in entriesByAmount.values) {
      final day = ChallengeDateUtils.normalize(entry.savedAt);
      map.putIfAbsent(day, () => []).add(entry);
    }
    for (final list in map.values) {
      list.sort((a, b) => a.amount.compareTo(b.amount));
    }
    return map;
  }

  ({int current, int best}) streaks({DateTime? today}) {
    return ChallengeDateUtils.calculateStreaks(
      entriesByAmount.values.map((e) => e.savedAt),
      today: today,
    );
  }

  /// Today's suggestion:
  /// 1. Tile matching the current challenge day number if in 1..maxAmount and pending.
  /// 2. Otherwise the smallest pending tile in 1..maxAmount.
  /// 3. Null if all tiles are completed.
  int? suggestedTile({DateTime? today}) {
    final dayNum =
        ChallengeDateUtils.challengeDayNumber(config.startDate, today: today);
    if (dayNum >= 1 && dayNum <= config.maxAmount && !isDone(dayNum)) {
      return dayNum;
    }
    for (int amount = 1; amount <= config.maxAmount; amount++) {
      if (!isDone(amount)) return amount;
    }
    return null;
  }

  List<int> get pendingAmounts {
    final pending = <int>[];
    for (int amount = 1; amount <= config.maxAmount; amount++) {
      if (!isDone(amount)) pending.add(amount);
    }
    return pending;
  }

  ChallengeState copyWith({
    ChallengeConfig? config,
    Map<int, SavingEntry>? entriesByAmount,
  }) {
    return ChallengeState(
      config: config ?? this.config,
      entriesByAmount: entriesByAmount ?? this.entriesByAmount,
    );
  }
}

class ChallengeNotifier extends Notifier<ChallengeState> {
  @override
  ChallengeState build() {
    final repo = ref.read(challengeRepositoryProvider);
    final loaded = repo.loadChallengeData();
    if (loaded == null) {
      return ChallengeState(
        config: ChallengeConfig(startDate: DateTime.now()),
        entriesByAmount: const {},
      );
    }
    return ChallengeState(
      config: loaded.config,
      entriesByAmount: {
        for (final entry in loaded.entries) entry.amount: entry,
      },
    );
  }

  Future<void> _persist() async {
    await ref
        .read(challengeRepositoryProvider)
        .saveChallengeData(state.config, state.entriesByAmount.values);
  }

  /// Marks one or more pending tiles as saved.
  /// Duplicate amounts or out-of-range amounts are ignored.
  /// Returns the list of newly added entries so callers can offer Undo.
  Future<List<SavingEntry>> markTiles(
    Iterable<int> amounts, {
    required DateTime savedAt,
    String? note,
    PaymentPlace paymentPlace = PaymentPlace.cash,
  }) async {
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    final added = <SavingEntry>[];
    final cleanNote = note?.trim().isEmpty == true ? null : note?.trim();

    for (final amount in amounts) {
      if (amount < 1 || amount > state.config.maxAmount) continue;
      if (updated.containsKey(amount)) continue; // Never count twice.

      final entry = SavingEntry(
        amount: amount,
        savedAt: savedAt,
        note: cleanNote,
        paymentPlace: paymentPlace,
      );
      updated[amount] = entry;
      added.add(entry);
    }

    if (added.isEmpty) return const [];

    state = state.copyWith(entriesByAmount: updated);
    await _persist();
    return added;
  }

  /// Updates an existing entry's date, note, and/or payment place.
  Future<void> updateEntry(
    int amount, {
    required DateTime savedAt,
    String? note,
    PaymentPlace? paymentPlace,
  }) async {
    final existing = state.entriesByAmount[amount];
    if (existing == null) return;

    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    final cleanNote = note?.trim().isEmpty == true ? null : note?.trim();
    updated[amount] = SavingEntry(
      amount: amount,
      savedAt: savedAt,
      note: cleanNote,
      paymentPlace: paymentPlace ?? existing.paymentPlace,
    );
    state = state.copyWith(entriesByAmount: updated);
    await _persist();
  }

  /// Removes one or more entries (used by Undo or Delete).
  /// Returns the removed entries so callers can restore them if needed.
  Future<List<SavingEntry>> unmarkTiles(Iterable<int> amounts) async {
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    final removed = <SavingEntry>[];

    for (final amount in amounts) {
      final entry = updated.remove(amount);
      if (entry != null) removed.add(entry);
    }

    if (removed.isEmpty) return const [];

    state = state.copyWith(entriesByAmount: updated);
    await _persist();
    return removed;
  }

  /// Restores previously removed entries (used by Undo after delete).
  Future<void> restoreEntries(Iterable<SavingEntry> entries) async {
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    for (final entry in entries) {
      if (entry.amount >= 1 && entry.amount <= state.config.maxAmount) {
        updated.putIfAbsent(entry.amount, () => entry);
      }
    }
    state = state.copyWith(entriesByAmount: updated);
    await _persist();
  }

  /// Updates startDate and/or maxAmount while preserving goal details.
  /// Any done tiles above [maxAmount] are removed (UI must confirm first).
  Future<void> updateConfig({
    required DateTime startDate,
    required int maxAmount,
  }) async {
    final nextConfig = state.config.copyWith(
      startDate: startDate,
      maxAmount: maxAmount,
    );
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount)
      ..removeWhere((amount, _) => amount > maxAmount);

    state = ChallengeState(config: nextConfig, entriesByAmount: updated);
    await _persist();
  }

  /// Updates goal name, optional custom goal amount, and optional photo file name.
  Future<void> updateGoal({
    String? goalName,
    int? goalAmount,
    bool clearGoalAmount = false,
    String? goalPhotoFileName,
    bool clearGoalPhoto = false,
  }) async {
    final cleanName =
        goalName?.trim().isEmpty == true ? null : goalName?.trim();
    final nextConfig = state.config.copyWith(
      goalName: cleanName,
      clearGoalName: cleanName == null,
      goalAmount: goalAmount,
      clearGoalAmount: clearGoalAmount || (goalAmount != null && goalAmount <= 0),
      goalPhotoFileName: goalPhotoFileName,
      clearGoalPhoto: clearGoalPhoto,
    );
    state = state.copyWith(config: nextConfig);
    await _persist();
  }

  /// Replaces current state with validated backup data.
  Future<void> importBackup(ChallengeData data) async {
    // Keep existing local photo only if it wasn't cleared; backups don't carry photo files.
    final oldPhoto = state.config.goalPhotoFileName;
    if (oldPhoto != null && data.config.goalPhotoFileName == null) {
      await GoalPhotoService.deletePhoto(oldPhoto);
    }
    state = ChallengeState(
      config: data.config,
      entriesByAmount: {
        for (final entry in data.entries) entry.amount: entry,
      },
    );
    await _persist();
  }

  /// Resets all entries, start date, goal name, goal amount, and deletes any saved goal photo.
  Future<void> resetAll() async {
    await GoalPhotoService.deletePhoto(state.config.goalPhotoFileName);
    state = ChallengeState(
      config: ChallengeConfig(startDate: DateTime.now()),
      entriesByAmount: const {},
    );
    await ref.read(challengeRepositoryProvider).clearChallengeData();
  }
}

final challengeProvider = NotifierProvider<ChallengeNotifier, ChallengeState>(
  ChallengeNotifier.new,
);
