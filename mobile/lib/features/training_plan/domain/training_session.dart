/// Periodization phase stored in `public.training_sessions.phase`.
enum TrainingPhase {
  base('base', 'Base'),
  endurance('endurance', 'Endurance'),
  peak('peak', 'Peak'),
  taper('taper', 'Taper');

  const TrainingPhase(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static TrainingPhase fromDb(String? value) {
    for (final phase in values) {
      if (phase.dbValue == value) {
        return phase;
      }
    }
    return TrainingPhase.base;
  }
}

/// Workout category stored in `public.training_sessions.session_type`.
enum SessionType {
  easy('easy', 'Easy Run'),
  longRun('long_run', 'Long Run'),
  tempo('tempo', 'Tempo'),
  interval('interval', 'Intervals'),
  recovery('recovery', 'Recovery'),
  strength('strength', 'Strength & Mobility'),
  race('race', 'Race Day');

  const SessionType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  /// Huawei Health Courses only accepts structured running workouts.
  bool get supportsWatchPush => this != SessionType.strength;

  static SessionType fromDb(String? value) {
    for (final type in values) {
      if (type.dbValue == value) {
        return type;
      }
    }
    return SessionType.easy;
  }
}

/// Completion state stored in `public.training_sessions.status`.
enum SessionStatus {
  upcoming('upcoming', 'Upcoming'),
  completed('completed', 'Done'),
  missed('missed', 'Missed'),
  skipped('skipped', 'Skipped');

  const SessionStatus(this.dbValue, this.label);

  final String dbValue;
  final String label;

  static SessionStatus fromDb(String? value) {
    for (final status in values) {
      if (status.dbValue == value) {
        return status;
      }
    }
    return SessionStatus.upcoming;
  }
}

/// Adaptive weekly load recommendation from TSB Form & recent cardiac drift.
enum AdaptiveStatus {
  progress(
    'PROGRESS',
    'Aerobic efficiency is strong — progressing volume safely.',
  ),
  hold(
    'HOLD',
    'Moderate fatigue or drift detected — holding weekly load steady.',
  ),
  deload(
    'DELOAD',
    'High fatigue or elevated drift — reducing volume by 20% to recover.',
  );

  const AdaptiveStatus(this.code, this.summary);

  final String code;
  final String summary;
}

/// Structured workout segment stored inside `structured_steps_json`.
class WorkoutStep {
  const WorkoutStep({
    required this.phase,
    required this.title,
    this.distanceKm,
    this.durationMin,
    this.hrZone,
    this.targetHrMin,
    this.targetHrMax,
    this.notes,
  });

  final String phase;
  final String title;
  final double? distanceKm;
  final int? durationMin;
  final String? hrZone;
  final int? targetHrMin;
  final int? targetHrMax;
  final String? notes;

  String get amountLabel {
    if (distanceKm != null && distanceKm! > 0) {
      return '${distanceKm!.toStringAsFixed(1)} km';
    }
    if (durationMin != null && durationMin! > 0) {
      return '$durationMin min';
    }
    return '';
  }

  Map<String, dynamic> toJson() => {
    'phase': phase,
    'title': title,
    if (distanceKm != null) 'distance_km': distanceKm,
    if (durationMin != null) 'duration_min': durationMin,
    if (hrZone != null) 'hr_zone': hrZone,
    if (targetHrMin != null) 'target_hr_min': targetHrMin,
    if (targetHrMax != null) 'target_hr_max': targetHrMax,
    if (notes != null) 'notes': notes,
  };

  factory WorkoutStep.fromMap(Map<String, dynamic> map) {
    return WorkoutStep(
      phase: (map['phase'] as String?) ?? 'Main Set',
      title: (map['title'] as String?) ?? 'Run Segment',
      distanceKm: (map['distance_km'] as num?)?.toDouble(),
      durationMin: (map['duration_min'] as num?)?.toInt(),
      hrZone: map['hr_zone'] as String?,
      targetHrMin: (map['target_hr_min'] as num?)?.toInt(),
      targetHrMax: (map['target_hr_max'] as num?)?.toInt(),
      notes: map['notes'] as String?,
    );
  }
}

/// Planned training session row from `public.training_sessions`.
class TrainingSession {
  const TrainingSession({
    required this.id,
    required this.scheduledDate,
    required this.phase,
    required this.sessionType,
    required this.title,
    required this.status,
    this.goalId,
    this.recommendedShoeId,
    this.targetDistanceKm,
    this.targetHrMin,
    this.targetHrMax,
    this.steps = const [],
    this.pushedToWatchAt,
  });

  final String id;
  final String? goalId;
  final String? recommendedShoeId;
  final DateTime scheduledDate;
  final TrainingPhase phase;
  final SessionType sessionType;
  final String title;
  final double? targetDistanceKm;
  final int? targetHrMin;
  final int? targetHrMax;
  final List<WorkoutStep> steps;
  final DateTime? pushedToWatchAt;
  final SessionStatus status;

  bool get isPushedToWatch => pushedToWatchAt != null;

  bool get isToday {
    final now = DateTime.now();
    return scheduledDate.year == now.year &&
        scheduledDate.month == now.month &&
        scheduledDate.day == now.day;
  }

  factory TrainingSession.fromMap(Map<String, dynamic> map) {
    final rawDate =
        DateTime.tryParse((map['scheduled_date'] as String?) ?? '') ??
        DateTime.now();
    final rawPushed = map['pushed_to_watch_at'] as String?;
    final rawSteps = map['structured_steps_json'];
    final steps = rawSteps is List
        ? rawSteps
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => WorkoutStep.fromMap(Map<String, dynamic>.from(e)))
              .toList(growable: false)
        : const <WorkoutStep>[];

    return TrainingSession(
      id: map['id'] as String,
      goalId: map['goal_id'] as String?,
      recommendedShoeId: map['recommended_shoe_id'] as String?,
      scheduledDate: DateTime(rawDate.year, rawDate.month, rawDate.day),
      phase: TrainingPhase.fromDb(map['phase'] as String?),
      sessionType: SessionType.fromDb(map['session_type'] as String?),
      title: (map['title'] as String?) ?? 'Training Session',
      targetDistanceKm: (map['target_distance_km'] as num?)?.toDouble(),
      targetHrMin: (map['target_hr_min'] as num?)?.toInt(),
      targetHrMax: (map['target_hr_max'] as num?)?.toInt(),
      steps: steps,
      pushedToWatchAt: rawPushed != null ? DateTime.tryParse(rawPushed) : null,
      status: SessionStatus.fromDb(map['status'] as String?),
    );
  }
}
