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

/// Optional callback hook invoked after local mutations so Drive sync
/// can upload changes in the background without creating a circular dependency.
final onChallengeLocalChangeProvider =
    Provider<void Function()?>((ref) => null);

/// Immutable snapshot of the challenge state.
/// Note: totalSaved is NEVER stored; it is always derived from [entriesByAmount].
class ChallengeState {
  const ChallengeState({
    required this.config,
    required this.entriesByAmount,
    this.deletedByAmount = const {},
  });

  final ChallengeConfig config;
  final Map<int, SavingEntry> entriesByAmount;
  final Map<int, DeletedTile> deletedByAmount;

  int get totalSaved =>
      entriesByAmount.values.fold(0, (sum, entry) => sum + entry.amount);

  int get goal => config.goal;

  int get effectiveGoal => config.effectiveGoal;

  int get remainingAmount => (goal - totalSaved).clamp(0, goal);

  int get tilesDoneCount => entriesByAmount.length;

  double get progress =>
      effectiveGoal == 0 ? 0.0 : (totalSaved / effectiveGoal).clamp(0.0, 1.0);

  bool isDone(int amount) => entriesByAmount.containsKey(amount);

  List<SavingEntry> get entriesSortedDesc {
    final list = entriesByAmount.values.toList()
      ..sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return list;
  }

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

  ChallengeData toChallengeData() => ChallengeData(
        config: config,
        entries: entriesByAmount.values.toList(),
        deletedEntries: deletedByAmount.values.toList(),
      );

  ChallengeState copyWith({
    ChallengeConfig? config,
    Map<int, SavingEntry>? entriesByAmount,
    Map<int, DeletedTile>? deletedByAmount,
  }) {
    return ChallengeState(
      config: config ?? this.config,
      entriesByAmount: entriesByAmount ?? this.entriesByAmount,
      deletedByAmount: deletedByAmount ?? this.deletedByAmount,
    );
  }
}

class ChallengeNotifier extends Notifier<ChallengeState> {
  String? get _activeAccountId =>
      ref.read(challengeRepositoryProvider).loadActiveAccount()?.accountId;

  @override
  ChallengeState build() {
    final repo = ref.read(challengeRepositoryProvider);
    final accountId = repo.loadActiveAccount()?.accountId;
    final loaded = repo.loadChallengeData(accountId: accountId);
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
      deletedByAmount: {
        for (final del in loaded.deletedEntries) del.amount: del,
      },
    );
  }

  void reloadFromActiveAccount() {
    final repo = ref.read(challengeRepositoryProvider);
    final accountId = repo.loadActiveAccount()?.accountId;
    final loaded = repo.loadChallengeData(accountId: accountId);
    if (loaded == null) {
      state = ChallengeState(
        config: ChallengeConfig(startDate: DateTime.now()),
        entriesByAmount: const {},
      );
    } else {
      state = ChallengeState(
        config: loaded.config,
        entriesByAmount: {
          for (final entry in loaded.entries) entry.amount: entry,
        },
        deletedByAmount: {
          for (final del in loaded.deletedEntries) del.amount: del,
        },
      );
    }
  }

  Future<void> _persist({bool triggerSync = true}) async {
    await ref.read(challengeRepositoryProvider).saveChallengeData(
          state.config,
          state.entriesByAmount.values,
          deletedEntries: state.deletedByAmount.values,
          accountId: _activeAccountId,
        );
    if (triggerSync) {
      ref.read(onChallengeLocalChangeProvider)?.call();
    }
  }

  Future<List<SavingEntry>> markTiles(
    Iterable<int> amounts, {
    required DateTime savedAt,
    String? note,
    PaymentPlace paymentPlace = PaymentPlace.cash,
  }) async {
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    final updatedDeleted = Map<int, DeletedTile>.from(state.deletedByAmount);
    final added = <SavingEntry>[];
    final cleanNote = note?.trim().isEmpty == true ? null : note?.trim();
    final nowUtc = DateTime.now().toUtc();

    for (final amount in amounts) {
      if (amount < 1 || amount > state.config.maxAmount) continue;
      if (updated.containsKey(amount)) continue;

      final entry = SavingEntry(
        amount: amount,
        savedAt: savedAt,
        note: cleanNote,
        paymentPlace: paymentPlace,
        updatedAt: nowUtc,
      );
      updated[amount] = entry;
      updatedDeleted.remove(amount);
      added.add(entry);
    }

    if (added.isEmpty) return const [];

    state = state.copyWith(
      entriesByAmount: updated,
      deletedByAmount: updatedDeleted,
    );
    await _persist();
    return added;
  }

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
      updatedAt: DateTime.now().toUtc(),
    );
    state = state.copyWith(entriesByAmount: updated);
    await _persist();
  }

  Future<List<SavingEntry>> unmarkTiles(Iterable<int> amounts) async {
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    final updatedDeleted = Map<int, DeletedTile>.from(state.deletedByAmount);
    final removed = <SavingEntry>[];
    final nowUtc = DateTime.now().toUtc();

    for (final amount in amounts) {
      final entry = updated.remove(amount);
      if (entry != null) {
        removed.add(entry);
        updatedDeleted[amount] = DeletedTile(amount: amount, deletedAt: nowUtc);
      }
    }

    if (removed.isEmpty) return const [];

    state = state.copyWith(
      entriesByAmount: updated,
      deletedByAmount: updatedDeleted,
    );
    await _persist();
    return removed;
  }

  Future<void> restoreEntries(Iterable<SavingEntry> entries) async {
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    final updatedDeleted = Map<int, DeletedTile>.from(state.deletedByAmount);
    final nowUtc = DateTime.now().toUtc();

    for (final entry in entries) {
      if (entry.amount >= 1 && entry.amount <= state.config.maxAmount) {
        updated.putIfAbsent(
          entry.amount,
          () => entry.copyWith(updatedAt: nowUtc),
        );
        updatedDeleted.remove(entry.amount);
      }
    }
    state = state.copyWith(
      entriesByAmount: updated,
      deletedByAmount: updatedDeleted,
    );
    await _persist();
  }

  Future<void> updateConfig({
    required DateTime startDate,
    required int maxAmount,
  }) async {
    final nowUtc = DateTime.now().toUtc();
    final nextConfig = state.config.copyWith(
      startDate: startDate,
      maxAmount: maxAmount,
      configUpdatedAt: nowUtc,
    );
    final updated = Map<int, SavingEntry>.from(state.entriesByAmount);
    final updatedDeleted = Map<int, DeletedTile>.from(state.deletedByAmount);

    final toRemove =
        updated.keys.where((amount) => amount > maxAmount).toList();
    for (final amount in toRemove) {
      updated.remove(amount);
      updatedDeleted[amount] = DeletedTile(amount: amount, deletedAt: nowUtc);
    }

    state = ChallengeState(
      config: nextConfig,
      entriesByAmount: updated,
      deletedByAmount: updatedDeleted,
    );
    await _persist();
  }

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
      clearGoalAmount:
          clearGoalAmount || (goalAmount != null && goalAmount <= 0),
      goalPhotoFileName: goalPhotoFileName,
      clearGoalPhoto: clearGoalPhoto,
      goalUpdatedAt: DateTime.now().toUtc(),
    );
    state = state.copyWith(config: nextConfig);
    await _persist();
  }

  Future<void> importBackup(
    ChallengeData data, {
    bool triggerSync = true,
  }) async {
    final oldPhoto = state.config.goalPhotoFileName;
    if (oldPhoto != null && data.config.goalPhotoFileName == null) {
      await GoalPhotoService.deletePhoto(oldPhoto);
    }
    state = ChallengeState(
      config: data.config,
      entriesByAmount: {
        for (final entry in data.entries) entry.amount: entry,
      },
      deletedByAmount: {
        for (final del in data.deletedEntries) del.amount: del,
      },
    );
    await _persist(triggerSync: triggerSync);
  }

  Future<void> resetAll() async {
    final nowUtc = DateTime.now().toUtc();
    final tombstones = <int, DeletedTile>{
      ...state.deletedByAmount,
      for (final amount in state.entriesByAmount.keys)
        amount: DeletedTile(amount: amount, deletedAt: nowUtc),
    };
    await GoalPhotoService.deletePhoto(state.config.goalPhotoFileName);
    state = ChallengeState(
      config: ChallengeConfig(
        startDate: DateTime.now(),
        configUpdatedAt: nowUtc,
        goalUpdatedAt: nowUtc,
      ),
      entriesByAmount: const {},
      deletedByAmount: tombstones,
    );
    // Persist tombstones so reset deletions propagate to other devices.
    await _persist();
  }
}

final challengeProvider = NotifierProvider<ChallengeNotifier, ChallengeState>(
  ChallengeNotifier.new,
);
