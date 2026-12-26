import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/google_drive_sync_service.dart';
import '../repositories/challenge_repository.dart';
import 'challenge_provider.dart';

/// Represents a conflict between local account data and Google Drive data.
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

/// Manages optional Google Drive appDataFolder sync for web users.
/// Tested directly with an injectable [GoogleDriveSyncService] or default instance.
class SyncNotifier extends Notifier<SyncState> {
  GoogleDriveSyncService get _drive => GoogleDriveSyncService.instance;
  ChallengeRepository get _repo => ref.read(challengeRepositoryProvider);

  @override
  SyncState build() {
    final account = _repo.loadActiveAccount();
    if (account == null) {
      return const SyncState();
    }
    return SyncState(
      account: account,
      syncEnabled: _repo.isSyncEnabled(account.accountId),
      pendingSync: _repo.isPendingSync(account.accountId),
      needsReconnect: true, // Token is in-memory only; user can work offline or tap Reconnect.
      lastSyncAt: _repo.loadLastSyncAt(account.accountId),
      lastRemoteModified: _repo.loadLastRemoteModified(account.accountId),
    );
  }

  /// Called automatically after any local mutation (mark, edit, undo, reset, goal/config).
  Future<void> onLocalDataChanged() async {
    final account = state.account;
    if (account == null || !state.syncEnabled) return;

    state = state.copyWith(
      pendingSync: true,
      needsReconnect: !state.hasLiveToken ? true : state.needsReconnect,
      clearError: true,
    );
    await _repo.setPendingSync(account.accountId, true);

    if (!state.hasLiveToken) {
      return;
    }

    await uploadWithPreCheck();
  }

  /// Signs in with Google, checks guest data migration, and optionally syncs with Drive.
  /// Returns `true` if sign-in completed, `false` if cancelled/failed.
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

      // Ask before moving guest data into an empty Google account.
      if (guestHasEntries && !accountLocalHasEntries) {
        final move =
            await askMoveGuestData(info.email, guestData.entries.length);
        if (move == null) {
          // User cancelled sign-in.
          state = state.copyWith(isSyncing: false);
          return false;
        }
        if (move == true) {
          await _repo.saveChallengeData(
            guestData.config,
            guestData.entries,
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
        await _reconcileAfterConnect(remote);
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

  /// Re-authorizes an expired GIS token without leaving the active account.
  Future<void> reconnect() async {
    final account = state.account;
    if (account == null) return;

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final info = await _drive.signIn(hintEmail: account.email);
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

  Future<void> _reconcileAfterConnect(DriveFileContent? remote) async {
    final account = state.account;
    if (account == null) return;

    final local = _repo.loadChallengeData(accountId: account.accountId);
    final localHasEntries = local != null && local.entries.isNotEmpty;

    if (remote == null) {
      if (localHasEntries) {
        await uploadWithPreCheck();
      }
      return;
    }

    final ChallengeData remoteData;
    try {
      remoteData = _repo.parseBackupJson(remote.jsonBody);
    } catch (_) {
      state = state.copyWith(
        errorMessage: 'Drive backup file is corrupted and was not loaded.',
      );
      return;
    }

    if (!localHasEntries) {
      await _applyRemoteData(remoteData, remote.metadata.modifiedTime);
      return;
    }

    if (ChallengeRepository.areEquivalent(local, remoteData)) {
      await _markSynced(account.accountId, remote.metadata.modifiedTime);
      return;
    }

    // Both local and Drive have different data -> never silently overwrite.
    state = state.copyWith(
      conflict: SyncConflict(
        localData: local,
        remoteData: remoteData,
        remoteFileId: remote.metadata.fileId,
        remoteModifiedTime: remote.metadata.modifiedTime,
        reason:
            'Your local data on this device differs from your Google Drive backup.',
      ),
    );
  }

  /// Checks Drive modifiedTime before every upload so a second device is never silently overwritten.
  Future<void> uploadWithPreCheck() async {
    final account = state.account;
    final token = state.accessToken;
    if (account == null || token == null || !state.syncEnabled) return;

    state = state.copyWith(isSyncing: true, clearError: true);
    try {
      final remoteMeta = await _drive.findBackupFile(token);
      final knownRemoteMod = state.lastRemoteModified;

      // If Drive has a file and its modifiedTime changed since our last sync -> conflict check!
      if (remoteMeta != null &&
          knownRemoteMod != null &&
          remoteMeta.modifiedTime != knownRemoteMod) {
        final remoteContent = await _drive.downloadBackupFile(token);
        if (remoteContent != null) {
          final remoteData = _repo.parseBackupJson(remoteContent.jsonBody);
          final localData = ref.read(challengeProvider).toChallengeData();
          if (!ChallengeRepository.areEquivalent(localData, remoteData)) {
            state = state.copyWith(
              isSyncing: false,
              conflict: SyncConflict(
                localData: localData,
                remoteData: remoteData,
                remoteFileId: remoteMeta.fileId,
                remoteModifiedTime: remoteMeta.modifiedTime,
                reason:
                    'Google Drive was updated by another device since your last sync.',
              ),
            );
            return;
          }
        }
      }

      // If we had never synced before (knownRemoteMod == null) but Drive already has a file:
      if (remoteMeta != null && knownRemoteMod == null) {
        final remoteContent = await _drive.downloadBackupFile(token);
        if (remoteContent != null) {
          final remoteData = _repo.parseBackupJson(remoteContent.jsonBody);
          final localData = ref.read(challengeProvider).toChallengeData();
          if (!ChallengeRepository.areEquivalent(localData, remoteData)) {
            state = state.copyWith(
              isSyncing: false,
              conflict: SyncConflict(
                localData: localData,
                remoteData: remoteData,
                remoteFileId: remoteMeta.fileId,
                remoteModifiedTime: remoteMeta.modifiedTime,
                reason:
                    'A backup already exists on Google Drive that differs from this device.',
              ),
            );
            return;
          }
        }
      }

      final current = ref.read(challengeProvider);
      final jsonStr = _repo.exportBackupJson(
        current.config,
        current.entriesByAmount.values,
        includeExportedAt: false,
      );

      final uploadedMeta = await _drive.uploadBackupFile(
        token,
        existingFileId: remoteMeta?.fileId,
        jsonContent: jsonStr,
      );

      await _markSynced(account.accountId, uploadedMeta.modifiedTime);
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

  Future<void> syncNow() async {
    if (!state.hasLiveToken) {
      await reconnect();
      return;
    }
    if (!state.syncEnabled) {
      await setSyncEnabled(true);
    }
    await uploadWithPreCheck();
  }

  Future<void> setSyncEnabled(bool enabled) async {
    final account = state.account;
    if (account == null) return;
    await _repo.setSyncEnabled(account.accountId, enabled);
    state = state.copyWith(syncEnabled: enabled, clearError: true);
    if (enabled && state.hasLiveToken) {
      state = state.copyWith(isSyncing: true, clearError: true);
      try {
        final remote = await _drive.downloadBackupFile(state.accessToken!);
        await _reconcileAfterConnect(remote);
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
        final jsonStr = _repo.exportBackupJson(
          conflict.localData.config,
          conflict.localData.entries,
          includeExportedAt: false,
        );
        final meta = await _drive.uploadBackupFile(
          token,
          existingFileId: conflict.remoteFileId,
          jsonContent: jsonStr,
        );
        await _markSynced(account.accountId, meta.modifiedTime);
      } on DriveSyncException catch (e) {
        state = state.copyWith(
          isSyncing: false,
          needsReconnect: e.needsReconnect,
          errorMessage: e.message,
        );
      }
    } else {
      await _applyRemoteData(conflict.remoteData, conflict.remoteModifiedTime);
    }
  }

  Future<void> _applyRemoteData(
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

  /// Signs out back to guest mode. Optionally removes this account's local data.
  Future<void> signOut({
    required bool removeLocalAccountData,
    bool revokeGoogleAccess = false,
  }) async {
    final account = state.account;
    final token = state.accessToken;

    if (revokeGoogleAccess && token != null && token.isNotEmpty) {
      await _drive.revokeToken(token);
    }

    if (account != null && removeLocalAccountData) {
      await _repo.removeAccountLocalData(account.accountId);
    }

    await _repo.saveActiveAccount(null);
    state = const SyncState();
    ref.read(challengeProvider.notifier).reloadFromActiveAccount();
  }

  /// Deletes the backup file from Drive appDataFolder and turns sync off
  /// so local changes are not re-uploaded automatically.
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
