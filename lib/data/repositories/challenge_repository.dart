import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/utils/date_utils.dart';
import '../models/app_settings.dart';
import '../models/challenge_config.dart';
import '../models/saving_entry.dart';

/// Bundle returned when loading or importing challenge data.
class ChallengeData {
  const ChallengeData({
    required this.config,
    required this.entries,
    this.deletedEntries = const [],
  });

  final ChallengeConfig config;
  final List<SavingEntry> entries;
  final List<DeletedTile> deletedEntries;
}

class ActiveGoogleAccount {
  const ActiveGoogleAccount({
    required this.accountId,
    required this.email,
  });

  final String accountId;
  final String email;

  Map<String, dynamic> toJson() => {
        'accountId': accountId,
        'email': email,
      };

  factory ActiveGoogleAccount.fromJson(Map<String, dynamic> json) {
    return ActiveGoogleAccount(
      accountId: json['accountId'] as String,
      email: json['email'] as String,
    );
  }
}

/// Handles offline JSON persistence in SharedPreferences (scoped per account)
/// and safe backup import/export.
class ChallengeRepository {
  ChallengeRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _guestChallengeKey = 'savings_challenge_data_v1';
  static const String _settingsKey = 'savings_challenge_settings_v1';
  static const String _activeAccountKey = 'active_google_account_v1';
  static const String _onboardingDoneKey = 'onboarding_completed_v1';

  /// Returns true only if the user already completed or skipped onboarding.
  /// People with saved tiles who never saw onboarding will see it once without losing data.
  bool isOnboardingCompleted() {
    return _prefs.getBool(_onboardingDoneKey) == true;
  }

  Future<void> markOnboardingCompleted() async {
    await _prefs.setBool(_onboardingDoneKey, true);
  }

  Future<void> clearOnboardingCompleted() async {
    await _prefs.remove(_onboardingDoneKey);
  }

  static String _dataKeyFor(String? accountId) {
    if (accountId == null || accountId.isEmpty) return _guestChallengeKey;
    return '${_guestChallengeKey}_google_$accountId';
  }

  static String _syncEnabledKey(String accountId) =>
      'sync_enabled_v1_$accountId';
  static String _lastSyncAtKey(String accountId) =>
      'last_sync_at_v1_$accountId';
  static String _lastRemoteModKey(String accountId) =>
      'last_remote_mod_v1_$accountId';
  static String _pendingSyncKey(String accountId) =>
      'pending_sync_v1_$accountId';

  ActiveGoogleAccount? loadActiveAccount() {
    final raw = _prefs.getString(_activeAccountKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic> &&
          decoded['accountId'] is String &&
          decoded['email'] is String) {
        return ActiveGoogleAccount.fromJson(decoded);
      }
    } catch (_) {}
    return null;
  }

  Future<void> saveActiveAccount(ActiveGoogleAccount? account) async {
    if (account == null) {
      await _prefs.remove(_activeAccountKey);
    } else {
      await _prefs.setString(_activeAccountKey, jsonEncode(account.toJson()));
    }
  }

  bool isSyncEnabled(String accountId) =>
      _prefs.getBool(_syncEnabledKey(accountId)) ?? true;

  Future<void> setSyncEnabled(String accountId, bool enabled) async {
    await _prefs.setBool(_syncEnabledKey(accountId), enabled);
  }

  DateTime? loadLastSyncAt(String accountId) {
    final raw = _prefs.getString(_lastSyncAtKey(accountId));
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> saveLastSyncAt(String accountId, DateTime? dt) async {
    if (dt == null) {
      await _prefs.remove(_lastSyncAtKey(accountId));
    } else {
      await _prefs.setString(_lastSyncAtKey(accountId), dt.toIso8601String());
    }
  }

  String? loadLastRemoteModified(String accountId) =>
      _prefs.getString(_lastRemoteModKey(accountId));

  Future<void> saveLastRemoteModified(String accountId, String? modTime) async {
    if (modTime == null || modTime.isEmpty) {
      await _prefs.remove(_lastRemoteModKey(accountId));
    } else {
      await _prefs.setString(_lastRemoteModKey(accountId), modTime);
    }
  }

  bool isPendingSync(String accountId) =>
      _prefs.getBool(_pendingSyncKey(accountId)) ?? false;

  Future<void> setPendingSync(String accountId, bool pending) async {
    await _prefs.setBool(_pendingSyncKey(accountId), pending);
  }

  /// Loads challenge config and entries for [accountId] (null = guest).
  /// Returns null if empty or corrupted so corrupted data never crashes the app.
  ChallengeData? loadChallengeData({String? accountId}) {
    final raw = _prefs.getString(_dataKeyFor(accountId));
    if (raw == null || raw.isEmpty) return null;

    try {
      return _decodeChallengePayload(raw, rejectFutureDates: false);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveChallengeData(
    ChallengeConfig config,
    Iterable<SavingEntry> entries, {
    Iterable<DeletedTile> deletedEntries = const [],
    String? accountId,
  }) async {
    final payload = {
      'version': 3,
      'config': config.toJson(),
      'entries': entries.map((e) => e.toJson()).toList(),
      if (deletedEntries.isNotEmpty)
        'deletedEntries': deletedEntries.map((d) => d.toJson()).toList(),
    };
    await _prefs.setString(_dataKeyFor(accountId), jsonEncode(payload));
  }

  Future<void> clearChallengeData({String? accountId}) async {
    await _prefs.remove(_dataKeyFor(accountId));
  }

  /// Removes all local data and sync metadata for a Google account on this device.
  Future<void> removeAccountLocalData(String accountId) async {
    await _prefs.remove(_dataKeyFor(accountId));
    await _prefs.remove(_syncEnabledKey(accountId));
    await _prefs.remove(_lastSyncAtKey(accountId));
    await _prefs.remove(_lastRemoteModKey(accountId));
    await _prefs.remove(_pendingSyncKey(accountId));
  }

  AppSettings loadSettings() {
    final raw = _prefs.getString(_settingsKey);
    if (raw == null || raw.isEmpty) return const AppSettings();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return AppSettings.fromJson(decoded);
      }
      return const AppSettings();
    } catch (_) {
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings settings) async {
    await _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
  }

  /// Creates a pretty-printed JSON string suitable for backup or Drive sync.
  String exportBackupJson(
    ChallengeConfig config,
    Iterable<SavingEntry> entries, {
    Iterable<DeletedTile> deletedEntries = const [],
    bool includeExportedAt = true,
  }) {
    final payload = {
      'app': 'savings_challenge',
      'version': 3,
      if (includeExportedAt) 'exportedAt': DateTime.now().toIso8601String(),
      'config': config.toJson(includePhotoFileName: false),
      'entries': entries.map((e) => e.toJson()).toList(),
      if (deletedEntries.isNotEmpty)
        'deletedEntries': deletedEntries.map((d) => d.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates a backup JSON string before touching any stored data.
  /// Throws [FormatException] with a user-friendly message if invalid.
  ChallengeData parseBackupJson(String rawJson, {DateTime? now}) {
    return _decodeChallengePayload(rawJson, rejectFutureDates: true, now: now);
  }

  /// Compares two ChallengeData snapshots ignoring entry order and exportedAt.
  static bool areEquivalent(ChallengeData a, ChallengeData b) {
    if (a.config.startDate != b.config.startDate) return false;
    if (a.config.maxAmount != b.config.maxAmount) return false;
    if ((a.config.goalName ?? '') != (b.config.goalName ?? '')) return false;
    if ((a.config.goalAmount ?? 0) != (b.config.goalAmount ?? 0)) return false;
    if (a.entries.length != b.entries.length) return false;

    final mapA = {for (final e in a.entries) e.amount: e};
    for (final eb in b.entries) {
      final ea = mapA[eb.amount];
      if (ea == null) return false;
      if (ea.savedAt != eb.savedAt) return false;
      if ((ea.note ?? '') != (eb.note ?? '')) return false;
      if (ea.paymentPlace != eb.paymentPlace) return false;
    }
    return true;
  }

  ChallengeData _decodeChallengePayload(
    String rawJson, {
    required bool rejectFutureDates,
    DateTime? now,
  }) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } catch (_) {
      throw const FormatException('File is not valid JSON.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Backup root must be a JSON object.');
    }

    final rawConfig = decoded['config'];
    if (rawConfig is! Map<String, dynamic>) {
      throw const FormatException('Missing or invalid "config" section.');
    }
    final config = ChallengeConfig.fromJson(rawConfig);

    final rawEntries = decoded['entries'];
    if (rawEntries is! List) {
      throw const FormatException('Missing or invalid "entries" list.');
    }

    final seenAmounts = <int>{};
    final entries = <SavingEntry>[];

    for (final item in rawEntries) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Each entry must be a JSON object.');
      }
      final entry = SavingEntry.fromJson(item);
      if (entry.amount > config.maxAmount) {
        throw FormatException(
          'Entry Rs ${entry.amount} exceeds maxAmount (${config.maxAmount}).',
        );
      }
      if (!seenAmounts.add(entry.amount)) {
        throw FormatException(
          'Duplicate amount Rs ${entry.amount} found in backup.',
        );
      }
      if (rejectFutureDates &&
          ChallengeDateUtils.isFutureDate(entry.savedAt, today: now)) {
        throw FormatException(
          'Entry Rs ${entry.amount} has a future date.',
        );
      }
      entries.add(entry);
    }

    final deletedEntries = <DeletedTile>[];
    final rawDeleted = decoded['deletedEntries'];
    if (rawDeleted is List) {
      for (final item in rawDeleted) {
        if (item is Map<String, dynamic>) {
          try {
            final del = DeletedTile.fromJson(item);
            if (!seenAmounts.contains(del.amount)) {
              deletedEntries.add(del);
            }
          } catch (_) {}
        }
      }
    }

    return ChallengeData(
      config: config,
      entries: entries,
      deletedEntries: deletedEntries,
    );
  }
}
