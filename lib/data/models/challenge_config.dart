import '../../core/utils/date_utils.dart';

/// Configuration for the savings challenge and optional personal goal.
class ChallengeConfig {
  ChallengeConfig({
    required DateTime startDate,
    this.maxAmount = 365,
    this.goalName,
    this.goalAmount,
    this.goalPhotoFileName,
    DateTime? configUpdatedAt,
    DateTime? goalUpdatedAt,
  })  : startDate = ChallengeDateUtils.normalize(startDate),
        configUpdatedAt = (configUpdatedAt ?? startDate).toUtc(),
        goalUpdatedAt = (goalUpdatedAt ?? startDate).toUtc();

  final DateTime startDate;
  final int maxAmount;
  final String? goalName;
  final int? goalAmount;
  final String? goalPhotoFileName;
  final DateTime configUpdatedAt;
  final DateTime goalUpdatedAt;

  int get goal => maxAmount * (maxAmount + 1) ~/ 2;

  int get effectiveGoal =>
      (goalAmount != null && goalAmount! > 0) ? goalAmount! : goal;

  ChallengeConfig copyWith({
    DateTime? startDate,
    int? maxAmount,
    String? goalName,
    bool clearGoalName = false,
    int? goalAmount,
    bool clearGoalAmount = false,
    String? goalPhotoFileName,
    bool clearGoalPhoto = false,
    DateTime? configUpdatedAt,
    DateTime? goalUpdatedAt,
  }) {
    return ChallengeConfig(
      startDate: startDate ?? this.startDate,
      maxAmount: maxAmount ?? this.maxAmount,
      goalName: clearGoalName ? null : (goalName ?? this.goalName),
      goalAmount: clearGoalAmount ? null : (goalAmount ?? this.goalAmount),
      goalPhotoFileName:
          clearGoalPhoto ? null : (goalPhotoFileName ?? this.goalPhotoFileName),
      configUpdatedAt: configUpdatedAt ?? this.configUpdatedAt,
      goalUpdatedAt: goalUpdatedAt ?? this.goalUpdatedAt,
    );
  }

  Map<String, dynamic> toJson({bool includePhotoFileName = true}) => {
        'startDate': startDate.toIso8601String(),
        'maxAmount': maxAmount,
        if (goalName != null && goalName!.trim().isNotEmpty)
          'goalName': goalName!.trim(),
        if (goalAmount != null && goalAmount! > 0) 'goalAmount': goalAmount,
        if (includePhotoFileName &&
            goalPhotoFileName != null &&
            goalPhotoFileName!.trim().isNotEmpty)
          'goalPhotoFileName': goalPhotoFileName!.trim(),
        'configUpdatedAt': configUpdatedAt.toUtc().toIso8601String(),
        'goalUpdatedAt': goalUpdatedAt.toUtc().toIso8601String(),
      };

  factory ChallengeConfig.fromJson(Map<String, dynamic> json) {
    final rawDate = json['startDate'];
    final rawMax = json['maxAmount'];
    if (rawDate is! String) {
      throw const FormatException('Invalid startDate');
    }
    final parsedDate = DateTime.parse(rawDate);
    final maxAmount = rawMax is int ? rawMax : int.parse(rawMax.toString());
    if (maxAmount < 1 || maxAmount > 10000) {
      throw const FormatException('maxAmount must be between 1 and 10000');
    }

    final rawGoalName = json['goalName'];
    final goalName =
        rawGoalName is String && rawGoalName.trim().isNotEmpty
            ? rawGoalName.trim()
            : null;

    int? goalAmount;
    final rawGoalAmount = json['goalAmount'];
    if (rawGoalAmount != null) {
      final parsedGoal = rawGoalAmount is int
          ? rawGoalAmount
          : int.tryParse(rawGoalAmount.toString());
      if (parsedGoal != null && parsedGoal > 0) {
        goalAmount = parsedGoal;
      }
    }

    final rawPhoto = json['goalPhotoFileName'];
    final goalPhotoFileName =
        rawPhoto is String && rawPhoto.trim().isNotEmpty ? rawPhoto.trim() : null;

    final rawCfgUpdated = json['configUpdatedAt'];
    final configUpdatedAt = rawCfgUpdated is String
        ? DateTime.tryParse(rawCfgUpdated)?.toUtc() ?? parsedDate.toUtc()
        : parsedDate.toUtc();

    final rawGoalUpdated = json['goalUpdatedAt'];
    final goalUpdatedAt = rawGoalUpdated is String
        ? DateTime.tryParse(rawGoalUpdated)?.toUtc() ?? parsedDate.toUtc()
        : parsedDate.toUtc();

    return ChallengeConfig(
      startDate: parsedDate,
      maxAmount: maxAmount,
      goalName: goalName,
      goalAmount: goalAmount,
      goalPhotoFileName: goalPhotoFileName,
      configUpdatedAt: configUpdatedAt,
      goalUpdatedAt: goalUpdatedAt,
    );
  }
}
