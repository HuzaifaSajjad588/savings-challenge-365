import '../../core/utils/date_utils.dart';

/// Configuration for the savings challenge and optional personal goal.
class ChallengeConfig {
  ChallengeConfig({
    required DateTime startDate,
    this.maxAmount = 365,
    this.goalName,
    this.goalAmount,
    this.goalPhotoFileName,
  }) : startDate = ChallengeDateUtils.normalize(startDate);

  final DateTime startDate;
  final int maxAmount;
  final String? goalName;
  final int? goalAmount;

  /// Only the file name (e.g. "goal_1735224000000.jpg") is stored, never a full path.
  final String? goalPhotoFileName;

  /// Challenge sum = 1 + 2 + ... + maxAmount = maxAmount * (maxAmount + 1) / 2.
  int get goal => maxAmount * (maxAmount + 1) ~/ 2;

  /// Uses custom [goalAmount] if set and > 0, otherwise falls back to challenge [goal].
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
  }) {
    return ChallengeConfig(
      startDate: startDate ?? this.startDate,
      maxAmount: maxAmount ?? this.maxAmount,
      goalName: clearGoalName ? null : (goalName ?? this.goalName),
      goalAmount: clearGoalAmount ? null : (goalAmount ?? this.goalAmount),
      goalPhotoFileName:
          clearGoalPhoto ? null : (goalPhotoFileName ?? this.goalPhotoFileName),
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

    return ChallengeConfig(
      startDate: parsedDate,
      maxAmount: maxAmount,
      goalName: goalName,
      goalAmount: goalAmount,
      goalPhotoFileName: goalPhotoFileName,
    );
  }
}
