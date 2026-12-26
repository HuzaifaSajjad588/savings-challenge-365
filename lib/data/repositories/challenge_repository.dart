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
  });

  final ChallengeConfig config;
  final List<SavingEntry> entries;
}

/// Handles offline JSON persistence in SharedPreferences and safe backup import/export.
class ChallengeRepository {
  ChallengeRepository(this._prefs);

  final SharedPreferences _prefs;

  static const String _challengeKey = 'savings_challenge_data_v1';
  static const String _settingsKey = 'savings_challenge_settings_v1';

  /// Loads challenge config and entries. Returns null if empty or corrupted
  /// so corrupted data never crashes the app.
  ChallengeData? loadChallengeData() {
    final raw = _prefs.getString(_challengeKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      return _decodeChallengePayload(raw, rejectFutureDates: false);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveChallengeData(
    ChallengeConfig config,
    Iterable<SavingEntry> entries,
  ) async {
    final payload = {
      'version': 1,
      'config': config.toJson(),
      'entries': entries.map((e) => e.toJson()).toList(),
    };
    await _prefs.setString(_challengeKey, jsonEncode(payload));
  }

  Future<void> clearChallengeData() async {
    await _prefs.remove(_challengeKey);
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

  /// Creates a pretty-printed JSON string suitable for saving/sharing as backup.
  String exportBackupJson(
    ChallengeConfig config,
    Iterable<SavingEntry> entries,
  ) {
    final payload = {
      'app': 'savings_challenge',
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'config': config.toJson(includePhotoFileName: false),
      'entries': entries.map((e) => e.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Validates a backup JSON string before touching any stored data.
  /// Throws [FormatException] with a user-friendly message if invalid.
  ChallengeData parseBackupJson(String rawJson, {DateTime? now}) {
    return _decodeChallengePayload(rawJson, rejectFutureDates: true, now: now);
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

    return ChallengeData(config: config, entries: entries);
  }
}
