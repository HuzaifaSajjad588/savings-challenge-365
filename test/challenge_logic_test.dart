import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:savings_challenge/core/utils/challenge_merge.dart';
import 'package:savings_challenge/core/utils/date_utils.dart';
import 'package:savings_challenge/core/utils/formatters.dart';
import 'package:savings_challenge/core/utils/tile_matcher.dart';
import 'package:savings_challenge/data/models/challenge_config.dart';
import 'package:savings_challenge/data/models/saving_entry.dart';
import 'package:savings_challenge/data/providers/challenge_provider.dart';
import 'package:savings_challenge/data/providers/sync_provider.dart';
import 'package:savings_challenge/data/repositories/challenge_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<ProviderContainer> createContainer({
    Map<String, Object> initialPrefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(initialPrefs);
    final prefs = await SharedPreferences.getInstance();
    return ProviderContainer(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
    );
  }

  group('Challenge calculations & rules', () {
    test('Goal for 365 days is Rs 66,795 and formatter matches', () {
      final config = ChallengeConfig(startDate: DateTime(2026, 1, 1));
      expect(config.goal, 66795);
      expect(AppFormatters.formatRupees(config.goal), 'Rs 66,795');
    });

    test('Marking Rs 365 on day 1 adds exactly Rs 365', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      final added = await notifier.markTiles(
        [365],
        savedAt: DateTime(2026, 1, 1, 9, 0),
      );

      final state = container.read(challengeProvider);
      expect(added.length, 1);
      expect(state.totalSaved, 365);
      expect(state.tilesDoneCount, 1);
      expect(state.remainingAmount, 66795 - 365);
    });

    test('Marking all 1..365 tiles totals exactly Rs 66,795', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      final allTiles = List.generate(365, (i) => i + 1);
      await notifier.markTiles(allTiles, savedAt: DateTime(2026, 1, 1));

      final state = container.read(challengeProvider);
      expect(state.tilesDoneCount, 365);
      expect(state.totalSaved, 66795);
      expect(state.remainingAmount, 0);
      expect(state.progress, 1.0);
      expect(state.suggestedTile(today: DateTime(2026, 1, 1)), isNull);
    });

    test('Same amount can never be counted twice', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      await notifier.markTiles([100], savedAt: DateTime(2026, 1, 1));
      final secondTry = await notifier.markTiles(
        [100, 100, 50],
        savedAt: DateTime(2026, 1, 2),
      );

      final state = container.read(challengeProvider);
      expect(secondTry.map((e) => e.amount).toList(), [50]);
      expect(state.totalSaved, 150);
      expect(state.tilesDoneCount, 2);
    });

    test('Undo immediately reverts totals and persists', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      await notifier.markTiles([25, 75], savedAt: DateTime(2026, 1, 1));
      expect(container.read(challengeProvider).totalSaved, 100);

      final removed = await notifier.unmarkTiles([25, 75]);
      expect(removed.length, 2);
      expect(container.read(challengeProvider).totalSaved, 0);

      await notifier.restoreEntries(removed);
      expect(container.read(challengeProvider).totalSaved, 100);
    });

    test('Suggested tile uses day number, falls back to smallest unmarked',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      final start = DateTime(2026, 1, 1);
      await notifier.updateConfig(startDate: start, maxAmount: 365);

      expect(
        container
            .read(challengeProvider)
            .suggestedTile(today: DateTime(2026, 1, 5)),
        5,
      );

      await notifier.markTiles([5], savedAt: DateTime(2026, 1, 5));
      expect(
        container
            .read(challengeProvider)
            .suggestedTile(today: DateTime(2026, 1, 5)),
        1,
      );

      expect(
        container
            .read(challengeProvider)
            .suggestedTile(today: DateTime(2027, 6, 1)),
        1,
      );
    });
  });

  group('I have Rs X (TileMatcher)', () {
    test('Picks exact sum with fewest tiles', () {
      final picked = TileMatcher.suggestTiles(
        pendingAmounts: [1, 2, 3, 4, 5, 10],
        targetAmount: 11,
      );
      expect(picked, [1, 10]);
      expect(picked.fold<int>(0, (s, a) => s + a), 11);
    });

    test('Picks closest sum below X when exact match is impossible', () {
      final picked = TileMatcher.suggestTiles(
        pendingAmounts: [4, 6, 10],
        targetAmount: 9,
      );
      expect(picked, [6]);
    });

    test('Never suggests a tile twice and never suggests done tiles', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      await notifier.markTiles([100, 50], savedAt: DateTime(2026, 1, 1));

      final pending = container.read(challengeProvider).pendingAmounts;
      final picked = TileMatcher.suggestTiles(
        pendingAmounts: pending,
        targetAmount: 150,
      );

      // Must not contain done tiles 100 or 50, and must have all unique tiles.
      expect(picked.contains(100), isFalse);
      expect(picked.contains(50), isFalse);
      expect(picked.toSet().length, picked.length);
      expect(picked.fold<int>(0, (s, a) => s + a), 150);
    });
  });

  group('Payment place & Goal card', () {
    test('Tracks totals per payment place and defaults old entries to Cash',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      await notifier.markTiles(
        [100],
        savedAt: DateTime(2026, 1, 1),
        paymentPlace: PaymentPlace.easypaisa,
      );
      await notifier.markTiles(
        [200],
        savedAt: DateTime(2026, 1, 2),
        paymentPlace: PaymentPlace.jazzCash,
      );
      await notifier.markTiles(
        [300],
        savedAt: DateTime(2026, 1, 3),
        paymentPlace: PaymentPlace.bank,
      );
      await notifier.markTiles([50], savedAt: DateTime(2026, 1, 4));

      final totals = container.read(challengeProvider).totalsByPaymentPlace;
      expect(totals[PaymentPlace.cash], 50);
      expect(totals[PaymentPlace.easypaisa], 100);
      expect(totals[PaymentPlace.jazzCash], 200);
      expect(totals[PaymentPlace.bank], 300);
    });

    test('Goal amount overrides progress denominator and caps at 100%, reset clears goal',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      await notifier.updateGoal(
        goalName: 'Laptop',
        goalAmount: 500,
        goalPhotoFileName: 'goal_123.jpg',
      );
      await notifier.markTiles([300, 350], savedAt: DateTime(2026, 1, 1));

      final state = container.read(challengeProvider);
      expect(state.effectiveGoal, 500);
      expect(state.progress, 1.0); // 650 / 500 capped at 1.0

      await notifier.resetAll();
      final resetState = container.read(challengeProvider);
      expect(resetState.config.goalName, isNull);
      expect(resetState.config.goalAmount, isNull);
      expect(resetState.config.goalPhotoFileName, isNull);
      expect(resetState.effectiveGoal, 66795);
    });
  });

  group('Calendar-date streaks', () {
    test('Uses calendar dates (not 24h) and handles multiple entries per day',
        () {
      final dates = [
        DateTime(2026, 5, 1, 23, 55),
        DateTime(2026, 5, 2, 0, 10),
        DateTime(2026, 5, 2, 18, 0),
        DateTime(2026, 5, 4, 12, 0),
        DateTime(2026, 5, 5, 9, 0),
        DateTime(2026, 5, 6, 9, 0),
      ];

      final onMay6 = ChallengeDateUtils.calculateStreaks(
        dates,
        today: DateTime(2026, 5, 6),
      );
      expect(onMay6.current, 3);
      expect(onMay6.best, 3);

      final onMay7 = ChallengeDateUtils.calculateStreaks(
        dates,
        today: DateTime(2026, 5, 7),
      );
      expect(onMay7.current, 3);

      final onMay8 = ChallengeDateUtils.calculateStreaks(
        dates,
        today: DateTime(2026, 5, 8),
      );
      expect(onMay8.current, 0);
      expect(onMay8.best, 3);
    });
  });

  group('Persistence & bad JSON resilience', () {
    test('Corrupted SharedPreferences JSON does not crash', () async {
      final container = await createContainer(
        initialPrefs: {'savings_challenge_data_v1': '{not valid json!!!'},
      );
      addTearDown(container.dispose);

      final state = container.read(challengeProvider);
      expect(state.totalSaved, 0);
      expect(state.config.maxAmount, 365);
    });

    test('Invalid backup JSON throws FormatException without overwriting',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final repo = container.read(challengeRepositoryProvider);
      expect(
        () => repo.parseBackupJson('{"config": {}, "entries": []}'),
        throwsFormatException,
      );
      expect(
        () => repo.parseBackupJson('not json'),
        throwsFormatException,
      );
    });

    test('Old v1 backup without paymentPlace or goal fields imports cleanly',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final repo = container.read(challengeRepositoryProvider);
      final oldBackup = jsonEncode({
        'version': 1,
        'config': {
          'startDate': DateTime(2026, 1, 1).toIso8601String(),
          'maxAmount': 365,
        },
        'entries': [
          {
            'amount': 42,
            'savedAt': DateTime(2026, 1, 2).toIso8601String(),
          }
        ],
      });

      final parsed = repo.parseBackupJson(oldBackup, now: DateTime(2026, 1, 5));
      expect(parsed.entries.single.amount, 42);
      expect(parsed.entries.single.paymentPlace, PaymentPlace.cash);
      expect(parsed.config.goalName, isNull);
      expect(parsed.config.goalAmount, isNull);
    });

    test('Valid v2 backup export and import round-trips goalAmount & paymentPlace',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      await notifier.updateGoal(
        goalName: 'Bike',
        goalAmount: 25000,
        goalPhotoFileName: 'local_only.jpg',
      );
      await notifier.markTiles(
        [10, 20],
        savedAt: DateTime(2026, 2, 1),
        paymentPlace: PaymentPlace.bank,
      );

      final state = container.read(challengeProvider);
      final repo = container.read(challengeRepositoryProvider);
      final jsonStr = repo.exportBackupJson(
        state.config,
        state.entriesByAmount.values,
      );

      final parsed = repo.parseBackupJson(jsonStr, now: DateTime(2026, 2, 10));
      expect(parsed.entries.length, 2);
      expect(parsed.entries.first.paymentPlace, PaymentPlace.bank);
      expect(parsed.config.goalName, 'Bike');
      expect(parsed.config.goalAmount, 25000);
      expect(parsed.config.goalPhotoFileName, isNull); // Not exported
    });
  });

  group('Multi-account local isolation & offline sync state', () {
    test('Guest and Google accounts stay strictly isolated', () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final repo = container.read(challengeRepositoryProvider);
      final notifier = container.read(challengeProvider.notifier);

      // Save as guest
      await notifier.markTiles([50], savedAt: DateTime(2026, 3, 1));
      expect(container.read(challengeProvider).totalSaved, 50);

      // Switch to Google account u1 (empty)
      await repo.saveActiveAccount(
        const ActiveGoogleAccount(accountId: 'u1', email: 'u1@example.com'),
      );
      notifier.reloadFromActiveAccount();
      expect(container.read(challengeProvider).totalSaved, 0);

      // Save Rs 300 in u1
      await notifier.markTiles([300], savedAt: DateTime(2026, 3, 2));
      expect(container.read(challengeProvider).totalSaved, 300);

      // Sign out keeping local u1 data -> back to guest (still Rs 50)
      await container
          .read(syncProvider.notifier)
          .signOut(removeLocalAccountData: false);
      expect(container.read(challengeProvider).totalSaved, 50);
      expect(repo.loadChallengeData(accountId: 'u1')?.entries.single.amount, 300);

      // Switch to u1, then sign out WITH removeLocalAccountData: true
      await repo.saveActiveAccount(
        const ActiveGoogleAccount(accountId: 'u1', email: 'u1@example.com'),
      );
      notifier.reloadFromActiveAccount();
      container.invalidate(syncProvider);
      await container
          .read(syncProvider.notifier)
          .signOut(removeLocalAccountData: true);
      expect(repo.loadChallengeData(accountId: 'u1'), isNull);
      expect(container.read(challengeProvider).totalSaved, 50);
    });

    test('Signed-in user opens app offline and saves offline with pendingSync',
        () async {
      SharedPreferences.setMockInitialValues({
        'active_google_account_v1': jsonEncode({
          'accountId': 'u2',
          'email': 'u2@example.com',
        }),
      });
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          onChallengeLocalChangeProvider.overrideWith(
            (ref) => () => ref.read(syncProvider.notifier).onLocalDataChanged(),
          ),
        ],
      );
      addTearDown(container.dispose);

      // Signed-in state loads immediately offline
      final sync = container.read(syncProvider);
      expect(sync.isSignedIn, isTrue);
      expect(sync.needsReconnect, isTrue);

      // Saving offline works and flags pendingSync
      await container
          .read(challengeProvider.notifier)
          .markTiles([120], savedAt: DateTime(2026, 4, 1));
      expect(container.read(challengeProvider).totalSaved, 120);
      expect(container.read(syncProvider).pendingSync, isTrue);
    });

    test('ChallengeRepository.areEquivalent detects differences for conflict check',
        () {
      final a = ChallengeData(
        config: ChallengeConfig(startDate: DateTime(2026, 1, 1)),
        entries: [SavingEntry(amount: 10, savedAt: DateTime(2026, 1, 1, 12))],
      );
      final bSame = ChallengeData(
        config: ChallengeConfig(startDate: DateTime(2026, 1, 1)),
        entries: [SavingEntry(amount: 10, savedAt: DateTime(2026, 1, 1, 12))],
      );
      final cDiff = ChallengeData(
        config: ChallengeConfig(startDate: DateTime(2026, 1, 1)),
        entries: [SavingEntry(amount: 20, savedAt: DateTime(2026, 1, 1, 12))],
      );
      expect(ChallengeRepository.areEquivalent(a, bSame), isTrue);
      expect(ChallengeRepository.areEquivalent(a, cDiff), isFalse);
    });
  });

  group('Per-tile updatedAt & tombstone merge engine', () {
    test('Two devices editing different tiles offline merge both tiles', () {
      final t0 = DateTime.utc(2026, 1, 1);
      final t1 = DateTime.utc(2026, 1, 2, 10);
      final t2 = DateTime.utc(2026, 1, 2, 11);

      final local = ChallengeData(
        config: ChallengeConfig(
          startDate: t0,
          goalName: 'Laptop',
          goalUpdatedAt: t1,
        ),
        entries: [
          SavingEntry(amount: 100, savedAt: t1, updatedAt: t1),
        ],
      );
      final remote = ChallengeData(
        config: ChallengeConfig(
          startDate: t0,
          goalName: 'New Laptop',
          goalUpdatedAt: t2,
        ),
        entries: [
          SavingEntry(amount: 200, savedAt: t2, updatedAt: t2),
        ],
      );

      final outcome = ChallengeMerge.merge(local: local, remote: remote);
      expect(outcome.needsUserChoice, isFalse);
      expect(outcome.merged.entries.map((e) => e.amount).toList(), [100, 200]);
      expect(outcome.merged.config.goalName, 'New Laptop');
    });

    test('Undone tile tombstone prevents undone tile from coming back', () {
      final t0 = DateTime.utc(2026, 1, 1);
      final tSave = DateTime.utc(2026, 1, 2, 10);
      final tUndo = DateTime.utc(2026, 1, 2, 12);

      // Device A undid Rs 50 at 12:00
      final local = ChallengeData(
        config: ChallengeConfig(startDate: t0),
        entries: const [],
        deletedEntries: [DeletedTile(amount: 50, deletedAt: tUndo)],
      );

      // Device B still had Rs 50 saved at 10:00
      final remote = ChallengeData(
        config: ChallengeConfig(startDate: t0),
        entries: [
          SavingEntry(amount: 50, savedAt: tSave, updatedAt: tSave),
        ],
      );

      final outcome = ChallengeMerge.merge(local: local, remote: remote);
      expect(outcome.needsUserChoice, isFalse);
      expect(outcome.merged.entries, isEmpty);
      expect(outcome.merged.deletedEntries.single.amount, 50);
    });

    test('Reset all creates tombstones so old remote tiles stay deleted',
        () async {
      final container = await createContainer();
      addTearDown(container.dispose);

      final notifier = container.read(challengeProvider.notifier);
      await notifier.markTiles([10, 20], savedAt: DateTime(2026, 1, 1));
      await notifier.resetAll();

      final local = container.read(challengeProvider).toChallengeData();
      expect(local.entries, isEmpty);
      expect(local.deletedEntries.map((d) => d.amount).toSet(), {10, 20});
    });
  });
}
