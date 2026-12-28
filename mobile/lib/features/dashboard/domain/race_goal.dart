import '../../activities/domain/running_activity.dart';

/// Active training focus or target race stored in `public.race_goals`.
class RaceGoal {
  const RaceGoal({
    required this.id,
    required this.raceName,
    required this.raceDate,
    required this.targetDistanceKm,
    required this.targetTimeSec,
    this.cutOffTimeSec,
    this.weeklyRunDays = 4,
    this.focusType = 'race',
    this.isActive = true,
  });

  /// Sentinel name prefix used for everyday non-race runners.
  static const String dailyFitnessDefaultName = 'Daily Running Fitness';

  final String id;
  final String raceName;
  final DateTime raceDate;
  final double targetDistanceKm;
  final int targetTimeSec;
  final int? cutOffTimeSec;
  final int weeklyRunDays;

  /// Explicit focus discriminator persisted in `public.race_goals.focus_type`
  /// (`'daily'` or `'race'`).
  final String focusType;
  final bool isActive;

  /// True when the runner chose Everyday / Daily Runner focus instead of a fixed race.
  bool get isDailyFitness => focusType == 'daily';

  /// Creates an in-memory daily fitness focus when no goal row exists yet.
  factory RaceGoal.dailyFitnessPreview({double weeklyTargetKm = 20.0}) {
    final now = DateTime.now();
    return RaceGoal(
      id: 'daily-fitness-preview',
      raceName: dailyFitnessDefaultName,
      raceDate: DateTime(now.year + 1, now.month, now.day),
      targetDistanceKm: weeklyTargetKm,
      targetTimeSec: (weeklyTargetKm * 390).round(),
      focusType: 'daily',
    );
  }

  int daysRemaining({DateTime? from}) {
    final now = from ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final raceDay = DateTime(raceDate.year, raceDate.month, raceDate.day);
    return raceDay.difference(today).inDays.clamp(0, 9999);
  }

  int weeksRemaining({DateTime? from}) {
    final days = daysRemaining(from: from);
    return (days / 7).ceil();
  }

  int get targetPaceSecKm {
    if (targetDistanceKm <= 0) {
      return 0;
    }
    return (targetTimeSec / targetDistanceKm).round();
  }

  String get formattedTargetTime => formatDuration(targetTimeSec);

  String get formattedTargetPace => formatPace(targetPaceSecKm);

  factory RaceGoal.fromMap(Map<String, dynamic> map) {
    final parsedDate =
        DateTime.tryParse((map['race_date'] as String?) ?? '') ??
        DateTime.now();
    final raceName = (map['race_name'] as String?) ?? 'Target Race';
    final rawFocus = map['focus_type'] as String?;
    final resolvedFocus = rawFocus == 'daily' || rawFocus == 'race'
        ? rawFocus!
        : (raceName.trim().toLowerCase().contains('daily') ? 'daily' : 'race');

    return RaceGoal(
      id: map['id'] as String,
      raceName: raceName,
      raceDate: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      targetDistanceKm: (map['target_distance_km'] as num?)?.toDouble() ?? 21.1,
      targetTimeSec: (map['target_time_sec'] as num?)?.toInt() ?? 9000,
      cutOffTimeSec: (map['cut_off_time_sec'] as num?)?.toInt(),
      weeklyRunDays: (map['weekly_run_days'] as num?)?.toInt() ?? 4,
      focusType: resolvedFocus,
      isActive: (map['is_active'] as bool?) ?? true,
    );
  }
}
