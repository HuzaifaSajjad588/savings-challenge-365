import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/google_drive_sync_service.dart';
import '../../core/utils/challenge_merge.dart';
import '../repositories/challenge_repository.dart';
import 'challenge_provider.dart';
import 'onboarding_provider.dart';

/// Represents an unresolvable conflict between local account data and Google Drive data.
class SyncConflict {
  const SyncConflict({
    required this.localData,
    required this.remoteData,
    required this.remoteFileId,
    required this.remoteModifiedTime,
    required this.reason,
  });

  final ChallengeData localData;
  final ChallengeData remoteData;
  final String? remoteFileId;
  final String remoteModifiedTime;
  final String reason;
}

class SyncState {
  const SyncState({
    this.account,
    this.accessToken,
    this.syncEnabled = true,
    this.isSyncing = false,
    this.pendingSync = false,
    this.needsReconnect = false,
    this.lastSyncAt,
    this.lastRemoteModified,
    this.errorMessage,
    this.conflict,
  });

  final ActiveGoogleAccount? account;
  final String? accessToken;
  final bool syncEnabled;
  final bool isSyncing;
  final bool pendingSync;
  final bool needsReconnect;
  final DateTime? lastSyncAt;
  final String? lastRemoteModified;
  final String? errorMessage;
  final SyncConflict? conflict;

  bool get isSignedIn => account != null;
  bool get hasLiveToken => accessToken != null && accessToken!.isNotEmpty;

  SyncState copyWith({
    ActiveGoogleAccount? account,
    bool clearAccount = false,
    String? accessToken,
    bool clearToken = false,
    bool? syncEnabled,
    bool? isSyncing,
    bool? pendingSync,
    bool? needsReconnect,
    DateTime? lastSyncAt,
    bool clearLastSyncAt = false,
    String? lastRemoteModified,
    bool clearLastRemoteModified = false,
    String? errorMessage,
    bool clearError = false,
    SyncConflict? conflict,
    bool clearConflict = false,
  }) {
    return SyncState(
      account: clearAccount ? null : (account ?? this.account),
      accessToken: clearToken ? null : (accessToken ?? this.accessToken),
      syncEnabled: syncEnabled ?? this.syncEnabled,
      isSyncing: isSyncing ?? this.isSyncing,
      pendingSync: pendingSync ?? this.pendingSync,
      needsReconnect: needsReconnect ?? this.needsReconnect,
      lastSyncAt: clearLastSyncAt ? null : (lastSyncAt ?? this.lastSyncAt),
      lastRemoteModified: clearLastRemoteModified
          ? null
          : (lastRemoteModified ?? this.lastRemoteModified),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      conflict: clearConflict ? null : (conflict ?? this.conflict),
    );
  }
}

/// Manages cross-platform Google Drive appDataFolder sync with per-tile merging.
class SyncNotifier extends Notifier<SyncState> {
  GoogleDriveSyncService get _drive => GoogleDriveSyncService.instance;
  ChallengeRepository get _repo => ref.read(challengeRepositoryProvider);

  Timer? _debounceTimer;

  @override
  SyncState build() {
    ref.onDispose(() {
      _debounceTimer?.cancel();
    });
    final account = _repo.loadActiveAccount();
    if (account == null) {
      return const SyncState();
    }
    return SyncState(
      account: account,
      syncEnabled: _repo.isSyncEnabled(account.accountId),
      pendingSync: _repo.isPendingSync(account.accountId),
      needsReconnect: true,
      lastSyncAt: _repo.loadLastSyncAt(account.accountId),
      lastRemoteModified: _repo.loadLastRemoteModified(account.accountId),
    );
  }

  /// Called after any local mutation (mark, edit, undo, reset, goal/config).
  /// Saves locally first, then schedules a 3-second debounced background sync.
  Future<void> onLocalDataChanged() async {
    final account = state.account;
    if (account == null || !state.syncEnabled) return;

    state = state.copyWith(
      pendingSync: true,
      needsReconnect: !state.hasLiveToken ? true : state.needsReconnect,
      clearError: true,
    );
    await _repo.setPendingSync(account.accountId, true);

    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(seconds: 3), () {
      tryAutoSync();
    });
  }

  /// Attempts silent token refresh (Android/Desktop) and syncs if enabled.
  /// Safe to call on app open, resume, connectivity restore, and periodic ticks.
  Future<void> tryAutoSync() async {
    final account = state.account;
    if (account == null || !state.syncEnabled || state.isSyncing) return;

    if (!state.hasLiveToken) {
      final refreshed = await _drive.trySilentRefresh(account.accountId);
      if (refreshed == null) {
        state = state.copyWith(needsReconnect: true);
        return;
      }
      state = state.copyWith(
        accessToken: refreshed.accessToken,
        needsReconnect: false,
      );
    }

    await uploadWithPreCheck();
  }

  Future<bool> signInAndSync({
    required Future<bool?> Function(String email, int guestEntryCount)
        askMoveGuestData,
    bool enableSyncImmediately = true,
  }) async {
    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final info = await _drive.signIn();
      final nextAccount = ActiveGoogleAccount(
        accountId: info.accountId,
        email: info.email,
      );

      final guestData = _repo.loadChallengeData(accountId: null);
      final accountLocal = _repo.loadChallengeData(accountId: info.accountId);
      final remote = await _drive.downloadBackupFile(info.accessToken);

      final guestHasEntries =
          guestData != null && guestData.entries.isNotEmpty;
      final accountLocalHasEntries =
          accountLocal != null && accountLocal.entries.isNotEmpty;

      if (guestHasEntries && !accountLocalHasEntries) {
        final move =
            await askMoveGuestData(info.email, guestData.entries.length);
        if (move == null) {
          state = state.copyWith(isSyncing: false);
          return false;
        }
        if (move == true) {
          await _repo.saveChallengeData(
            guestData.config,
            guestData.entries,
            deletedEntries: guestData.deletedEntries,
            accountId: info.accountId,
          );
          await _repo.clearChallengeData(accountId: null);
        }
      }

      await _repo.saveActiveAccount(nextAccount);
      await _repo.setSyncEnabled(info.accountId, enableSyncImmediately);
      ref.read(challengeProvider.notifier).reloadFromActiveAccount();

      final lastRemoteMod = _repo.loadLastRemoteModified(info.accountId);
      state = SyncState(
        account: nextAccount,
        accessToken: info.accessToken,
        syncEnabled: enableSyncImmediately,
        isSyncing: false,
        pendingSync: _repo.isPendingSync(info.accountId),
        needsReconnect: false,
        lastSyncAt: _repo.loadLastSyncAt(info.accountId),
        lastRemoteModified: lastRemoteMod,
      );

      if (enableSyncImmediately) {
        await _reconcileWithRemote(remote);
      }
      return true;
    } on DriveSyncException catch (e) {
      state = state.copyWith(
        isSyncing: false,
        needsReconnect: e.needsReconnect,
        errorMessage: e.message,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        errorMessage: 'Sign-in failed: $e',
      );
      return false;
    }
  }

  Future<void> reconnect() async {
    final account = state.account;
    if (account == null) return;

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final refreshed = await _drive.trySilentRefresh(account.accountId);
      final info = refreshed ?? await _drive.signIn(hintEmail: account.email);
      if (info.accountId != account.accountId) {
        state = state.copyWith(
          isSyncing: false,
          errorMessage:
              'Signed into ${info.email} instead of ${account.email}. Sign out first to switch accounts.',
        );
        return;
      }

      state = state.copyWith(
        accessToken: info.accessToken,
        needsReconnect: false,
        isSyncing: false,
      );

      if (state.syncEnabled) {
        await syncNow();
      }
    } on DriveSyncException catch (e) {
      state = state.copyWith(
        isSyncing: false,
        needsReconnect: true,
        errorMessage: e.message,
      );
    }
  }

  Future<void> _reconcileWithRemote(DriveFileContent? remote) async {
    final account = state.account;
    final token = state.accessToken;
    if (account == null || token == null) return;

    final local = ref.read(challengeProvider).toChallengeData();
    final localHasData =
        local.entries.isNotEmpty || local.deletedEntries.isNotEmpty;

    if (remote == null) {
      if (localHasData) {
        await _uploadData(local, existingFileId: null);
      } else {
        await _markSynced(account.accountId, '');
      }
      return;
    }

    final ChallengeData remoteData;
    try {
      remoteData = _repo.parseBackupJson(remote.jsonBody);
    } catch (_) {
      state = state.copyWith(
        isSyncing: false,
        errorMessage: 'Drive backup file is corrupted and was not loaded.',
      );
      return;
    }

    if (!localHasData) {
      await _applyMergedLocal(remoteData, remote.metadata.modifiedTime);
      return;
    }

    if (ChallengeRepository.areEquivalent(local, remoteData)) {
      await _markSynced(account.accountId, remote.metadata.modifiedTime);
      return;
    }

    // Per-tile updatedAt + tombstone merge
    final outcome = ChallengeMerge.merge(local: local, remote: remoteData);
    if (outcome.needsUserChoice) {
      state = state.copyWith(
        isSyncing: false,
        conflict: SyncConflict(
          localData: local,
          remoteData: remoteData,
          remoteFileId: remote.metadata.fileId,
          remoteModifiedTime: remote.metadata.modifiedTime,
          reason: outcome.conflictReason ??
              'Local data differs from Google Drive and could not auto-merge.',
        ),
      );
      return;
    }

    final merged = outcome.merged;
    if (!ChallengeRepository.areEquivalent(local, merged)) {
      await ref
          .read(challengeProvider.notifier)
          .importBackup(merged, triggerSync: false);
    }

    if (!ChallengeRepository.areEquivalent(remoteData, merged)) {
      await _uploadData(merged, existingFileId: remote.metadata.fileId);
    } else {
      await _markSynced(account.accountId, remote.metadata.modifiedTime);
    }
  }

  /// Re-reads the remote file before every upload and merges per-tile.
  Future<void> uploadWithPreCheck() async {
    final account = state.account;
    final token = state.accessToken;
    if (account == null || token == null || !state.syncEnabled) return;

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final remote = await _drive.downloadBackupFile(token);
      await _reconcileWithRemote(remote);
    } on DriveSyncException catch (e) {
      state = state.copyWith(
        isSyncing: false,
        needsReconnect: e.needsReconnect,
        errorMessage: e.message,
      );
    } catch (e) {
      state = state.copyWith(
        isSyncing: false,
        errorMessage: 'Sync failed: $e',
      );
    }
  }

  Future<void> _uploadData(
    ChallengeData data, {
    required String? existingFileId,
  }) async {
    final account = state.account;
    final token = state.accessToken;
    if (account == null || token == null) return;

    final jsonStr = _repo.exportBackupJson(
      data.config,
      data.entries,
      deletedEntries: data.deletedEntries,
      includeExportedAt: false,
    );

    final uploadedMeta = await _drive.uploadBackupFile(
      token,
      existingFileId: existingFileId,
      jsonContent: jsonStr,
    );

    await _markSynced(account.accountId, uploadedMeta.modifiedTime);
  }

  Future<void> syncNow() async {
    if (!state.hasLiveToken) {
      await reconnect();
      return;
    }
    if (!state.syncEnabled) {
      await setSyncEnabled(true);
      return;
    }
    await uploadWithPreCheck();
  }

  Future<void> setSyncEnabled(bool enabled) async {
    final account = state.account;
    if (account == null) return;
    await _repo.setSyncEnabled(account.accountId, enabled);
    state = state.copyWith(syncEnabled: enabled, clearError: true);
    if (enabled) {
      await tryAutoSync();
    }
  }

  Future<void> resolveConflict({required bool keepLocal}) async {
    final conflict = state.conflict;
    final account = state.account;
    final token = state.accessToken;
    if (conflict == null || account == null) return;

    state = state.copyWith(
      isSyncing: true,
      clearConflict: true,
      clearError: true,
    );

    if (keepLocal) {
      if (token == null) {
        state = state.copyWith(isSyncing: false, needsReconnect: true);
        return;
      }
      try {
        await _uploadData(
          conflict.localData,
          existingFileId: conflict.remoteFileId,
        );
      } on DriveSyncException catch (e) {
        state = state.copyWith(
          isSyncing: false,
          needsReconnect: e.needsReconnect,
          errorMessage: e.message,
        );
      }
    } else {
      await _applyMergedLocal(conflict.remoteData, conflict.remoteModifiedTime);
    }
  }

  Future<void> _applyMergedLocal(
    ChallengeData remoteData,
    String remoteModifiedTime,
  ) async {
    final account = state.account;
    if (account == null) return;

    await ref
        .read(challengeProvider.notifier)
        .importBackup(remoteData, triggerSync: false);
    await _markSynced(account.accountId, remoteModifiedTime);
  }

  Future<void> _markSynced(String accountId, String remoteModifiedTime) async {
    final now = DateTime.now();
    await _repo.saveLastRemoteModified(accountId, remoteModifiedTime);
    await _repo.saveLastSyncAt(accountId, now);
    await _repo.setPendingSync(accountId, false);
    state = state.copyWith(
      isSyncing: false,
      pendingSync: false,
      needsReconnect: false,
      lastSyncAt: now,
      lastRemoteModified: remoteModifiedTime,
      clearError: true,
    );
  }

  Future<void> signOut({
    required bool removeLocalAccountData,
    bool revokeGoogleAccess = false,
  }) async {
    _debounceTimer?.cancel();
    final account = state.account;
    final token = state.accessToken;

    if (account != null) {
      if (revokeGoogleAccess) {
        await _drive.revokeToken(token ?? '', accountId: account.accountId);
      } else {
        await _drive.signOut(account.accountId);
      }
      if (removeLocalAccountData) {
        await _repo.removeAccountLocalData(account.accountId);
      }
    }

    await _repo.saveActiveAccount(null);
    state = const SyncState();
    ref.read(challengeProvider.notifier).reloadFromActiveAccount();
    await ref.read(onboardingCompletedProvider.notifier).resetOnboarding();
  }

  Future<void> deleteDriveData() async {
    final account = state.account;
    var token = state.accessToken;
    if (account == null) return;

    if (token == null || token.isEmpty) {
      await reconnect();
      token = state.accessToken;
      if (token == null || token.isEmpty) return;
    }

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final remoteMeta = await _drive.findBackupFile(token);
      if (remoteMeta != null) {
        await _drive.deleteBackupFile(token, remoteMeta.fileId);
      }

      await _repo.saveLastRemoteModified(account.accountId, null);
      await _repo.saveLastSyncAt(account.accountId, null);
      await _repo.setPendingSync(account.accountId, false);
      await _repo.setSyncEnabled(account.accountId, false);

      state = state.copyWith(
        isSyncing: false,
        syncEnabled: false,
        pendingSync: false,
        clearLastSyncAt: true,
        clearLastRemoteModified: true,
        clearConflict: true,
        clearError: true,
      );
    } on DriveSyncException catch (e) {
      state = state.copyWith(
        isSyncing: false,
        needsReconnect: e.needsReconnect,
        errorMessage: e.message,
      );
    }
  }
}

final syncProvider = NotifierProvider<SyncNotifier, SyncState>(
  SyncNotifier.new,
);
