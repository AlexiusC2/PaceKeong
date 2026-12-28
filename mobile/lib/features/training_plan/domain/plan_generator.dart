import '../../activities/domain/running_activity.dart';
import '../../dashboard/domain/race_goal.dart';
import '../../dashboard/domain/wellness_log.dart';
import 'training_session.dart';

/// Evaluates whether the runner should progress, hold, or deload this week.
AdaptiveStatus computeAdaptiveStatus({
  WellnessLog? latestWellness,
  List<RunningActivity> recentRuns = const [],
}) {
  final form = latestWellness?.effectiveForm;
  if (form != null && form < -20) {
    return AdaptiveStatus.deload;
  }

  final drifts = recentRuns
      .where((r) => r.activityType.isRunning && r.cardiacDriftPct != null)
      .take(3)
      .map((r) => r.cardiacDriftPct!)
      .toList(growable: false);
  final avgDrift = drifts.isEmpty
      ? null
      : drifts.reduce((a, b) => a + b) / drifts.length;

  if (avgDrift != null && avgDrift >= 9.0) {
    return AdaptiveStatus.deload;
  }
  if ((form != null && form < -8) || (avgDrift != null && avgDrift >= 6.5)) {
    return AdaptiveStatus.hold;
  }
  return AdaptiveStatus.progress;
}

/// Resolves the periodization phase from remaining weeks until race day.
TrainingPhase resolvePhaseForWeeksLeft(int weeksLeft) {
  if (weeksLeft <= 2) {
    return TrainingPhase.taper;
  }
  if (weeksLeft <= 6) {
    return TrainingPhase.peak;
  }
  if (weeksLeft <= 14) {
    return TrainingPhase.endurance;
  }
  return TrainingPhase.base;
}

/// Draft row ready to be inserted into `public.training_sessions`.
class GeneratedSessionDraft {
  const GeneratedSessionDraft({
    required this.scheduledDate,
    required this.phase,
    required this.sessionType,
    required this.title,
    this.targetDistanceKm,
    this.targetHrMin,
    this.targetHrMax,
    this.steps = const [],
  });

  final DateTime scheduledDate;
  final TrainingPhase phase;
  final SessionType sessionType;
  final String title;
  final double? targetDistanceKm;
  final int? targetHrMin;
  final int? targetHrMax;
  final List<WorkoutStep> steps;

  Map<String, dynamic> toInsertMap({
    required String userId,
    String? goalId,
    String? recommendedShoeId,
  }) {
    final isoDate =
        '${scheduledDate.year.toString().padLeft(4, '0')}-'
        '${scheduledDate.month.toString().padLeft(2, '0')}-'
        '${scheduledDate.day.toString().padLeft(2, '0')}';

    return {
      'user_id': userId,
      'goal_id': ?goalId,
      if (recommendedShoeId != null && sessionType.supportsWatchPush)
        'recommended_shoe_id': recommendedShoeId,
      'scheduled_date': isoDate,
      'phase': phase.dbValue,
      'session_type': sessionType.dbValue,
      'title': title,
      if (targetDistanceKm != null) 'target_distance_km': targetDistanceKm,
      if (targetHrMin != null) 'target_hr_min': targetHrMin,
      if (targetHrMax != null) 'target_hr_max': targetHrMax,
      'structured_steps_json': steps.map((s) => s.toJson()).toList(),
      'status': SessionStatus.upcoming.dbValue,
    };
  }
}

/// Generates a 4-week structured training block tailored to [goal] & [status].
List<GeneratedSessionDraft> generateRollingTrainingBlock({
  required RaceGoal goal,
  required AdaptiveStatus status,
  DateTime? startFrom,
  int weeks = 4,
}) {
  final anchor = startFrom ?? DateTime.now();
  final today = DateTime(anchor.year, anchor.month, anchor.day);
  final monday = today.subtract(Duration(days: today.weekday - 1));

  final baseFactor = switch (status) {
    AdaptiveStatus.progress => 1.0,
    AdaptiveStatus.hold => 0.92,
    AdaptiveStatus.deload => 0.80,
  };

  final distScale = goal.isDailyFitness
      ? (goal.targetDistanceKm / 24.5).clamp(0.55, 1.8)
      : (goal.targetDistanceKm / 21.1).clamp(0.55, 1.5);
  final drafts = <GeneratedSessionDraft>[];

  for (var w = 0; w < weeks; w++) {
    final weekStart = monday.add(Duration(days: w * 7));
    final weeksLeft = goal.weeksRemaining(from: weekStart);
    final phase = goal.isDailyFitness
        ? (w.isEven ? TrainingPhase.base : TrainingPhase.endurance)
        : resolvePhaseForWeeksLeft(weeksLeft);
    final progression = phase == TrainingPhase.taper
        ? 0.72
        : (1.0 + w * 0.06) * baseFactor;

    double roundHalf(double km) => ((km * 2).round() / 2).clamp(3.0, 32.0);

    final easyKm = roundHalf(6.0 * distScale * progression);
    final qualityKm = roundHalf(7.5 * distScale * progression);
    final longKm = roundHalf(11.0 * distScale * progression);

    // Tue: Zone 2 Aerobic Base
    drafts.add(
      GeneratedSessionDraft(
        scheduledDate: weekStart.add(const Duration(days: 1)),
        phase: phase,
        sessionType: SessionType.easy,
        title: 'Zone 2 Aerobic Base',
        targetDistanceKm: easyKm,
        targetHrMin: 132,
        targetHrMax: 148,
        steps: [
          const WorkoutStep(
            phase: 'Warmup',
            title: 'Relaxed Jog Warmup',
            distanceKm: 1.0,
            hrZone: 'Z1',
            targetHrMin: 115,
            targetHrMax: 131,
            notes: 'Keep cadence smooth and breathing nasal.',
          ),
          WorkoutStep(
            phase: 'Main Set',
            title: 'Steady Aerobic Z2',
            distanceKm: (easyKm - 2.0).clamp(2.0, 20.0),
            hrZone: 'Z2',
            targetHrMin: 132,
            targetHrMax: 148,
            notes: 'Conversational pace — cap heart rate to minimize drift.',
          ),
          const WorkoutStep(
            phase: 'Cooldown',
            title: 'Easy Cooldown',
            distanceKm: 1.0,
            hrZone: 'Z1',
            targetHrMin: 110,
            targetHrMax: 130,
          ),
        ],
      ),
    );

    // Thu: Tempo / Cruise or Strides depending on phase
    final isTempo =
        phase == TrainingPhase.endurance || phase == TrainingPhase.peak;
    drafts.add(
      GeneratedSessionDraft(
        scheduledDate: weekStart.add(const Duration(days: 3)),
        phase: phase,
        sessionType: isTempo ? SessionType.tempo : SessionType.easy,
        title: isTempo ? 'Aerobic Tempo Cruise' : 'Easy Run + Strides',
        targetDistanceKm: qualityKm,
        targetHrMin: isTempo ? 148 : 132,
        targetHrMax: isTempo ? 164 : 148,
        steps: [
          const WorkoutStep(
            phase: 'Warmup',
            title: 'Easy Warmup',
            distanceKm: 1.5,
            hrZone: 'Z1',
            targetHrMin: 115,
            targetHrMax: 131,
          ),
          WorkoutStep(
            phase: 'Main Set',
            title: isTempo ? 'Threshold / Z3 Tempo' : 'Aerobic Z2 Cruise',
            distanceKm: (qualityKm - 2.5).clamp(2.5, 18.0),
            hrZone: isTempo ? 'Z3' : 'Z2',
            targetHrMin: isTempo ? 148 : 132,
            targetHrMax: isTempo ? 164 : 148,
            notes: isTempo
                ? 'Controlled comfortably-hard rhythm without surging.'
                : 'Finish with 4x20s light strides on flat ground.',
          ),
          const WorkoutStep(
            phase: 'Cooldown',
            title: 'Relaxed Cooldown',
            distanceKm: 1.0,
            hrZone: 'Z1',
            targetHrMin: 110,
            targetHrMax: 130,
          ),
        ],
      ),
    );

    // Sat: Progressive Long Run
    drafts.add(
      GeneratedSessionDraft(
        scheduledDate: weekStart.add(const Duration(days: 5)),
        phase: phase,
        sessionType: SessionType.longRun,
        title: 'Weekend Aerobic Long Run',
        targetDistanceKm: longKm,
        targetHrMin: 134,
        targetHrMax: 152,
        steps: [
          const WorkoutStep(
            phase: 'Warmup',
            title: 'Easy Opening KM',
            distanceKm: 2.0,
            hrZone: 'Z1',
            targetHrMin: 118,
            targetHrMax: 133,
          ),
          WorkoutStep(
            phase: 'Main Set',
            title: 'Sustained Long Aerobic',
            distanceKm: (longKm - 3.0).clamp(4.0, 28.0),
            hrZone: 'Z2',
            targetHrMin: 134,
            targetHrMax: 152,
            notes: 'Take water/electrolytes every 30 min; practice race gels.',
          ),
          const WorkoutStep(
            phase: 'Cooldown',
            title: 'Easy Finish',
            distanceKm: 1.0,
            hrZone: 'Z1',
            targetHrMin: 115,
            targetHrMax: 132,
          ),
        ],
      ),
    );

    // Sun: Strength & Mobility (PaceKeong checklist — not pushed to Huawei Courses)
    drafts.add(
      GeneratedSessionDraft(
        scheduledDate: weekStart.add(const Duration(days: 6)),
        phase: phase,
        sessionType: SessionType.strength,
        title: 'Runner Strength & Mobility',
        steps: const [
          WorkoutStep(
            phase: 'Mobility',
            title: 'Hip & Ankle Mobility Flow',
            durationMin: 8,
            notes:
                'Dynamic leg swings, ankle dorsiflexion, world greatest stretch.',
          ),
          WorkoutStep(
            phase: 'Strength',
            title: 'Single-Leg Glute & Calf Stability',
            durationMin: 20,
            notes:
                'Single-leg glute bridge, Bulgarian split squat, eccentric calf raises.',
          ),
        ],
      ),
    );
  }

  final raceDay = DateTime(
    goal.raceDate.year,
    goal.raceDate.month,
    goal.raceDate.day,
  );
  return drafts
      .where(
        (d) =>
            !d.scheduledDate.isBefore(today) &&
            (goal.isDailyFitness || !d.scheduledDate.isAfter(raceDay)),
      )
      .toList(growable: false);
}

/// Pacing split segment for `C5 · Race Strategy & Fueling`.
class RacePaceSegment {
  const RacePaceSegment({
    required this.rangeLabel,
    required this.title,
    required this.targetPaceSecKm,
    required this.cue,
  });

  final String rangeLabel;
  final String title;
  final int targetPaceSecKm;
  final String cue;

  String get formattedPace => formatPace(targetPaceSecKm);
}

/// Hydration & carbohydrate fueling checkpoint for race day.
class FuelingCheckpoint {
  const FuelingCheckpoint({
    required this.marker,
    required this.action,
    required this.detail,
  });

  final String marker;
  final String action;
  final String detail;
}

class RaceStrategyPlan {
  const RaceStrategyPlan({
    required this.goal,
    required this.effectiveCotSec,
    required this.marginBeforeCotSec,
    required this.segments,
    required this.fuelingPlan,
  });

  final RaceGoal goal;
  final int effectiveCotSec;
  final int marginBeforeCotSec;
  final List<RacePaceSegment> segments;
  final List<FuelingCheckpoint> fuelingPlan;

  bool get beatsCutOff => marginBeforeCotSec > 0;
}

/// Builds a negative-split pacing strategy and tropical fueling schedule.
RaceStrategyPlan buildRaceStrategy(RaceGoal goal) {
  final dist = goal.targetDistanceKm.clamp(0.5, 250.0);
  final avgPace = goal.targetPaceSecKm;
  final defaultCot = dist >= 40
      ? 25200 // 7:00:00 FM
      : dist >= 20
      ? 12600 // 3:30:00 HM
      : dist >= 8
      ? 5400 // 1:30:00 10K
      : 2700; // 0:45:00 5K & shorter
  final cotSec = goal.cutOffTimeSec ?? defaultCot;

  final List<RacePaceSegment> segments;
  if (dist < 4.0) {
    final mid = (dist / 2).toStringAsFixed(1);
    segments = <RacePaceSegment>[
      RacePaceSegment(
        rangeLabel: 'KM 0–$mid',
        title: 'Controlled First Half',
        targetPaceSecKm: avgPace + 6,
        cue: 'Settle into smooth breathing and hold back early adrenaline.',
      ),
      RacePaceSegment(
        rangeLabel: 'KM $mid–${dist.toStringAsFixed(1)}',
        title: 'Strong Negative Split',
        targetPaceSecKm: (avgPace - 6).clamp(180, 999),
        cue: 'Quick cadence and controlled kick to the finish line.',
      ),
    ];
  } else {
    final totalInt = dist.round();
    final q1End = (dist * 0.25).round().clamp(1, totalInt - 2);
    final q2End = (dist * 0.65).round().clamp(q1End + 1, totalInt - 1);
    final q3End = (dist * 0.88).round().clamp(q2End, totalInt);
    final hasFinalPush = q3End < totalInt;

    segments = <RacePaceSegment>[
      RacePaceSegment(
        rangeLabel: 'KM 1–$q1End',
        title: 'Controlled Start',
        targetPaceSecKm: avgPace + 10,
        cue: 'Hold back adrenaline and stay strictly in Zone 2.',
      ),
      RacePaceSegment(
        rangeLabel: 'KM ${q1End + 1}–$q2End',
        title: 'Aerobic Cruise',
        targetPaceSecKm: avgPace,
        cue: 'Lock into goal rhythm; drink at every water station.',
      ),
      if (hasFinalPush) ...[
        RacePaceSegment(
          rangeLabel: 'KM ${q2End + 1}–$q3End',
          title: 'Mental Focus',
          targetPaceSecKm: (avgPace - 4).clamp(180, 999),
          cue: 'Shorten stride slightly to keep cadence >= 170 spm.',
        ),
        RacePaceSegment(
          rangeLabel: 'KM ${q3End + 1}–${dist.toStringAsFixed(1)}',
          title: 'Strong Finish',
          targetPaceSecKm: (avgPace - 10).clamp(180, 999),
          cue: 'Empty the tank safely if HR & legs feel controlled.',
        ),
      ] else
        RacePaceSegment(
          rangeLabel: 'KM ${q2End + 1}–${dist.toStringAsFixed(1)}',
          title: 'Strong Finish',
          targetPaceSecKm: (avgPace - 8).clamp(180, 999),
          cue: 'Keep cadence crisp and finish strong without over-striding.',
        ),
    ];
  }

  final fueling = <FuelingCheckpoint>[
    const FuelingCheckpoint(
      marker: '15m Pre-Start',
      action: '1 Energy Gel + 200 ml water',
      detail: 'Top off glycogen before gun time in humid tropical weather.',
    ),
  ];

  if (dist >= 15) {
    final g1Km = (dist * 0.33).round();
    final g2Km = (dist * 0.66).round();
    fueling.addAll([
      FuelingCheckpoint(
        marker: 'KM $g1Km',
        action: 'Gel #1 (25g carbs) + water',
        detail: 'Take before you feel hungry to delay late cardiac drift.',
      ),
      FuelingCheckpoint(
        marker: 'KM $g2Km',
        action: 'Gel #2 (25g carbs) + electrolytes',
        detail: 'Sip isotonic/sodium to prevent cramps in final 5K.',
      ),
    ]);
  }
  if (dist >= 30) {
    fueling.add(
      const FuelingCheckpoint(
        marker: 'KM 28 & KM 35',
        action: 'Gel #3 & #4 + salt capsule',
        detail: 'Maintain 50–60g carbs/hour through marathon wall.',
      ),
    );
  }

  return RaceStrategyPlan(
    goal: goal,
    effectiveCotSec: cotSec,
    marginBeforeCotSec: cotSec - goal.targetTimeSec,
    segments: segments,
    fuelingPlan: fueling,
  );
}
