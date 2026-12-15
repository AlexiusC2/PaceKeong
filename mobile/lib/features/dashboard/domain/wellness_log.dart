/// Daily readiness interpretation derived from TSB Form and sleep signals.
enum ReadinessLevel {
  fresh('Fresh · Race Ready'),
  optimal('Ready · Optimal Load'),
  fatigued('Building · Monitor Recovery'),
  overreaching('Deload Recommended');

  const ReadinessLevel(this.label);

  final String label;
}

/// Daily wellness & training-load row synced from Huawei TruSense via Intervals.icu.
class WellnessLog {
  const WellnessLog({
    required this.id,
    required this.logDate,
    this.restingHr,
    this.hrvMs,
    this.sleepHours,
    this.sleepScore,
    this.vo2max,
    this.steps,
    this.ctlFitness,
    this.atlFatigue,
    this.tsbForm,
  });

  final String id;
  final DateTime logDate;
  final int? restingHr;
  final double? hrvMs;
  final double? sleepHours;
  final int? sleepScore;
  final double? vo2max;
  final int? steps;
  final double? ctlFitness;
  final double? atlFatigue;
  final double? tsbForm;

  /// Computes TSB Form when present or falls back to `CTL - ATL`.
  double? get effectiveForm {
    if (tsbForm != null) {
      return tsbForm;
    }
    if (ctlFitness != null && atlFatigue != null) {
      return ctlFitness! - atlFatigue!;
    }
    return null;
  }

  ReadinessLevel get readinessLevel {
    final form = effectiveForm;
    if (form != null) {
      if (form < -20) {
        return ReadinessLevel.overreaching;
      }
      if (form < -8) {
        return ReadinessLevel.fatigued;
      }
      if (form >= 5) {
        return ReadinessLevel.fresh;
      }
      return ReadinessLevel.optimal;
    }
    if (sleepHours != null && sleepHours! < 5.5) {
      return ReadinessLevel.fatigued;
    }
    return ReadinessLevel.optimal;
  }

  factory WellnessLog.fromMap(Map<String, dynamic> map) {
    final parsedDate =
        DateTime.tryParse((map['log_date'] as String?) ?? '') ?? DateTime.now();
    return WellnessLog(
      id: map['id'] as String,
      logDate: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      restingHr: (map['resting_hr'] as num?)?.toInt(),
      hrvMs: (map['hrv_ms'] as num?)?.toDouble(),
      sleepHours: (map['sleep_hours'] as num?)?.toDouble(),
      sleepScore: (map['sleep_score'] as num?)?.toInt(),
      vo2max: (map['vo2max'] as num?)?.toDouble(),
      steps: (map['steps'] as num?)?.toInt(),
      ctlFitness: (map['ctl_fitness'] as num?)?.toDouble(),
      atlFatigue: (map['atl_fatigue'] as num?)?.toDouble(),
      tsbForm: (map['tsb_form'] as num?)?.toDouble(),
    );
  }
}
