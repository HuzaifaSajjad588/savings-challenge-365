import '../../data/models/challenge_config.dart';
import '../../data/models/saving_entry.dart';
import '../../data/repositories/challenge_repository.dart';

class MergeOutcome {
  const MergeOutcome({
    required this.merged,
    required this.needsUserChoice,
    this.conflictReason,
  });

  final ChallengeData merged;
  final bool needsUserChoice;
  final String? conflictReason;
}

/// Deterministic per-tile + tombstone + timestamp-based merge engine.
class ChallengeMerge {
  ChallengeMerge._();

  static MergeOutcome merge({
    required ChallengeData local,
    required ChallengeData remote,
  }) {
    // 1. Merge config (startDate, maxAmount) by latest configUpdatedAt.
    final useRemoteConfig =
        remote.config.configUpdatedAt.isAfter(local.config.configUpdatedAt);
    final chosenStartDate =
        useRemoteConfig ? remote.config.startDate : local.config.startDate;
    final chosenMaxAmount =
        useRemoteConfig ? remote.config.maxAmount : local.config.maxAmount;
    final chosenConfigUpdatedAt = useRemoteConfig
        ? remote.config.configUpdatedAt
        : local.config.configUpdatedAt;

    // Check unresolvable tie on config
    if (local.config.configUpdatedAt == remote.config.configUpdatedAt &&
        (local.config.startDate != remote.config.startDate ||
            local.config.maxAmount != remote.config.maxAmount)) {
      return MergeOutcome(
        merged: local,
        needsUserChoice: true,
        conflictReason: 'Challenge settings were changed at the exact same time.',
      );
    }

    // 2. Merge goal (goalName, goalAmount) by latest goalUpdatedAt.
    // Preserve local goalPhotoFileName since photos are device-local.
    final useRemoteGoal =
        remote.config.goalUpdatedAt.isAfter(local.config.goalUpdatedAt);
    final chosenGoalName =
        useRemoteGoal ? remote.config.goalName : local.config.goalName;
    final chosenGoalAmount =
        useRemoteGoal ? remote.config.goalAmount : local.config.goalAmount;
    final chosenGoalUpdatedAt = useRemoteGoal
        ? remote.config.goalUpdatedAt
        : local.config.goalUpdatedAt;

    final mergedConfig = ChallengeConfig(
      startDate: chosenStartDate,
      maxAmount: chosenMaxAmount,
      goalName: chosenGoalName,
      goalAmount: chosenGoalAmount,
      goalPhotoFileName: local.config.goalPhotoFileName,
      configUpdatedAt: chosenConfigUpdatedAt,
      goalUpdatedAt: chosenGoalUpdatedAt,
    );

    // 3. Index entries & tombstones by amount
    final localEntries = {for (final e in local.entries) e.amount: e};
    final remoteEntries = {for (final e in remote.entries) e.amount: e};
    final localDeleted = {for (final d in local.deletedEntries) d.amount: d};
    final remoteDeleted = {for (final d in remote.deletedEntries) d.amount: d};

    final allAmounts = <int>{
      ...localEntries.keys,
      ...remoteEntries.keys,
      ...localDeleted.keys,
      ...remoteDeleted.keys,
    };

    final mergedEntries = <SavingEntry>[];
    final mergedDeleted = <DeletedTile>[];

    for (final amount in allAmounts) {
      if (amount < 1 || amount > chosenMaxAmount) continue;

      final le = localEntries[amount];
      final re = remoteEntries[amount];
      final ld = localDeleted[amount];
      final rd = remoteDeleted[amount];

      // Pick newest entry between local and remote
      SavingEntry? newestEntry;
      if (le != null && re != null) {
        if (le.updatedAt.isAfter(re.updatedAt)) {
          newestEntry = le;
        } else if (re.updatedAt.isAfter(le.updatedAt)) {
          newestEntry = re;
        } else {
          // Equal timestamp: if values differ, ask user; otherwise identical.
          if (le.savedAt != re.savedAt ||
              (le.note ?? '') != (re.note ?? '') ||
              le.paymentPlace != re.paymentPlace) {
            return MergeOutcome(
              merged: local,
              needsUserChoice: true,
              conflictReason:
                  'Tile Rs $amount was edited differently at the same timestamp.',
            );
          }
          newestEntry = le;
        }
      } else {
        newestEntry = le ?? re;
      }

      // Pick newest tombstone between local and remote
      DeletedTile? newestDel;
      if (ld != null && rd != null) {
        newestDel = ld.deletedAt.isAfter(rd.deletedAt) ? ld : rd;
      } else {
        newestDel = ld ?? rd;
      }

      // Compare newest entry vs newest tombstone
      if (newestEntry != null && newestDel != null) {
        if (newestDel.deletedAt.isAfter(newestEntry.updatedAt) ||
            newestDel.deletedAt.isAtSameMomentAs(newestEntry.updatedAt)) {
          mergedDeleted.add(newestDel);
        } else {
          mergedEntries.add(newestEntry);
        }
      } else if (newestEntry != null) {
        mergedEntries.add(newestEntry);
      } else if (newestDel != null) {
        mergedDeleted.add(newestDel);
      }
    }

    mergedEntries.sort((a, b) => a.amount.compareTo(b.amount));
    mergedDeleted.sort((a, b) => a.amount.compareTo(b.amount));

    return MergeOutcome(
      merged: ChallengeData(
        config: mergedConfig,
        entries: mergedEntries,
        deletedEntries: mergedDeleted,
      ),
      needsUserChoice: false,
    );
  }
}
