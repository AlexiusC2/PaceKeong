/// Activity classification synced from Huawei Health -> Intervals.icu.
enum ActivityType {
  run('run', 'Outdoor Run'),
  trailRun('trail_run', 'Trail Run'),
  treadmill('treadmill', 'Treadmill'),
  walk('walk', 'Walk'),
  strength('strength', 'Strength'),
  other('other', 'Other');

  const ActivityType(this.dbValue, this.label);

  final String dbValue;
  final String label;

  /// Only running types count toward running shoe foam mileage.
  bool get isRunning =>
      this == ActivityType.run ||
      this == ActivityType.trailRun ||
      this == ActivityType.treadmill;

  static ActivityType fromDb(String? value) {
    for (final type in values) {
      if (type.dbValue == value) {
        return type;
      }
    }
    return ActivityType.run;
  }
}

/// Per-kilometer split parsed from `public.activities.splits_json`.
class ActivitySplit {
  const ActivitySplit({
    required this.km,
    required this.paceSecKm,
    this.avgHr,
    this.avgCadence,
    this.elevationDeltaM,
    this.tag,
  });

  final int km;
  final int paceSecKm;
  final int? avgHr;
  final int? avgCadence;
  final double? elevationDeltaM;
  final String? tag;

  String get formattedPace => formatPace(paceSecKm);

  /// Human-readable split tag normalized from `analytics.ts` (`steady`, `surge`, `run_walk`).
  String? get displayTag {
    final raw = tag?.trim().toLowerCase();
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return switch (raw) {
      'run_walk' || 'walk' => 'Walk',
      'surge' => 'Surge',
      'drop' => 'Drop',
      'steady' => 'Steady',
      _ => tag,
    };
  }

  factory ActivitySplit.fromMap(Map<String, dynamic> map) {
    final rawFlag = (map['flag'] ?? map['tag']) as String?;
    return ActivitySplit(
      km: (map['km'] as num?)?.toInt() ?? 0,
      paceSecKm: (map['pace_sec_km'] as num?)?.toInt() ?? 0,
      avgHr: (map['avg_hr'] as num?)?.toInt(),
      avgCadence: (map['avg_cadence'] as num?)?.toInt(),
      elevationDeltaM: (map['elevation_delta_m'] as num?)?.toDouble(),
      tag: rawFlag,
    );
  }
}

/// Coaching anomaly flag parsed from `public.activities.anomalies_json`.
class ActivityAnomaly {
  const ActivityAnomaly({
    required this.type,
    required this.message,
    this.km,
    this.severity,
  });

  final String type;
  final String message;
  final int? km;
  final String? severity;

  factory ActivityAnomaly.fromMap(Map<String, dynamic> map) {
    return ActivityAnomaly(
      type: (map['type'] as String?) ?? 'info',
      message: (map['message'] as String?) ?? '',
      km: (map['km'] as num?)?.toInt(),
      severity: map['severity'] as String?,
    );
  }
}

/// Synced activity row from `public.activities` with Huawei-first metadata.
class RunningActivity {
  const RunningActivity({
    required this.id,
    required this.title,
    required this.startedAt,
    required this.distanceKm,
    required this.durationSec,
    required this.activityType,
    required this.isIndoor,
    this.shoeId,
    this.avgPaceSecKm,
    this.avgHr,
    this.maxHr,
    this.avgCadence,
    this.elevationGainM,
    this.cardiacDriftPct,
    this.trainingLoad,
    this.gctMs,
    this.verticalOscCm,
    this.balanceLeftPct,
    this.routePolyline,
    this.hrZones = const {},
    this.splits = const [],
    this.anomalies = const [],
    this.rpe,
    this.notes,
    this.locationLabel,
    this.feelTags = const [],
  });

  final String id;
  final String? shoeId;
  final String title;
  final DateTime startedAt;
  final double distanceKm;
  final int durationSec;
  final int? avgPaceSecKm;
  final int? avgHr;
  final int? maxHr;
  final int? avgCadence;
  final double? elevationGainM;
  final double? cardiacDriftPct;
  final double? trainingLoad;
  final int? gctMs;
  final double? verticalOscCm;
  final double? balanceLeftPct;
  final String? routePolyline;
  final Map<String, double> hrZones;
  final List<ActivitySplit> splits;
  final List<ActivityAnomaly> anomalies;
  final int? rpe;
  final String? notes;
  final ActivityType activityType;
  final bool isIndoor;
  final String? locationLabel;
  final List<String> feelTags;

  int get effectivePaceSecKm {
    if (avgPaceSecKm != null && avgPaceSecKm! > 0) {
      return avgPaceSecKm!;
    }
    if (distanceKm <= 0) {
      return 0;
    }
    return (durationSec / distanceKm).round();
  }

  String get formattedPace => formatPace(effectivePaceSecKm);

  String get formattedDuration => formatDuration(durationSec);

  String get formattedDate => formatShortDate(startedAt);

  bool get hasRoute =>
      routePolyline != null && routePolyline!.trim().isNotEmpty;

  bool get needsCheckIn => rpe == null && feelTags.isEmpty;

  factory RunningActivity.fromMap(Map<String, dynamic> map) {
    final rawZones = map['hr_zones_json'];
    final zones = <String, double>{};
    if (rawZones is Map) {
      for (final entry in rawZones.entries) {
        final v = entry.value;
        if (v is num) {
          zones[entry.key.toString()] = v.toDouble();
        }
      }
    }

    final rawSplits = map['splits_json'];
    final splits = rawSplits is List
        ? rawSplits
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => ActivitySplit.fromMap(Map<String, dynamic>.from(e)))
              .toList(growable: false)
        : const <ActivitySplit>[];

    final rawAnomalies = map['anomalies_json'];
    final anomalies = rawAnomalies is List
        ? rawAnomalies
              .whereType<Map<dynamic, dynamic>>()
              .map((e) => ActivityAnomaly.fromMap(Map<String, dynamic>.from(e)))
              .toList(growable: false)
        : const <ActivityAnomaly>[];

    final rawFeel = map['feel_tags'];
    final feelTags = rawFeel is List
        ? rawFeel.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    return RunningActivity(
      id: map['id'] as String,
      shoeId: map['shoe_id'] as String?,
      title: (map['title'] as String?) ?? 'Run',
      startedAt:
          DateTime.tryParse((map['started_at'] as String?) ?? '')?.toLocal() ??
          DateTime.now(),
      distanceKm: (map['distance_km'] as num?)?.toDouble() ?? 0,
      durationSec: (map['duration_sec'] as num?)?.toInt() ?? 0,
      avgPaceSecKm: (map['avg_pace_sec_km'] as num?)?.toInt(),
      avgHr: (map['avg_hr'] as num?)?.toInt(),
      maxHr: (map['max_hr'] as num?)?.toInt(),
      avgCadence: (map['avg_cadence'] as num?)?.toInt(),
      elevationGainM: (map['elevation_gain_m'] as num?)?.toDouble(),
      cardiacDriftPct: (map['cardiac_drift_pct'] as num?)?.toDouble(),
      trainingLoad: (map['training_load'] as num?)?.toDouble(),
      gctMs: (map['gct_ms'] as num?)?.toInt(),
      verticalOscCm: (map['vertical_osc_cm'] as num?)?.toDouble(),
      balanceLeftPct: (map['balance_left_pct'] as num?)?.toDouble(),
      routePolyline: map['route_polyline'] as String?,
      hrZones: zones,
      splits: splits,
      anomalies: anomalies,
      rpe: (map['rpe'] as num?)?.toInt(),
      notes: map['notes'] as String?,
      activityType: ActivityType.fromDb(map['activity_type'] as String?),
      isIndoor: (map['is_indoor'] as bool?) ?? false,
      locationLabel: map['location_label'] as String?,
      feelTags: feelTags,
    );
  }
}

/// Formats pace in seconds/km as `M'SS"/km` (e.g. `8'23"/km`).
String formatPace(int secPerKm) {
  if (secPerKm <= 0) {
    return '--\'--"/km';
  }
  final minutes = secPerKm ~/ 60;
  final seconds = secPerKm % 60;
  return "$minutes'${seconds.toString().padLeft(2, '0')}\"/km";
}

/// Formats duration in seconds as `H:MM:SS` or `MM:SS`.
String formatDuration(int totalSeconds) {
  if (totalSeconds <= 0) {
    return '0:00';
  }
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Formats a local timestamp cleanly without external intl dependencies.
String formatShortDate(DateTime date) {
  final wd = _weekdays[date.weekday - 1];
  final mo = _months[date.month - 1];
  final hh = date.hour.toString().padLeft(2, '0');
  final mm = date.minute.toString().padLeft(2, '0');
  return '$wd, $mo ${date.day} · $hh:$mm';
}
