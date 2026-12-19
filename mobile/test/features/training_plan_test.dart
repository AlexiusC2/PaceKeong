import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pacekeong/app.dart';
import 'package:pacekeong/features/activities/data/activities_repository.dart';
import 'package:pacekeong/features/activities/domain/running_activity.dart';
import 'package:pacekeong/features/dashboard/data/dashboard_repository.dart';
import 'package:pacekeong/features/dashboard/domain/race_goal.dart';
import 'package:pacekeong/features/dashboard/domain/wellness_log.dart';
import 'package:pacekeong/features/shoes/data/shoes_repository.dart';
import 'package:pacekeong/features/shoes/domain/shoe.dart';
import 'package:pacekeong/features/training_plan/data/training_plan_repository.dart';
import 'package:pacekeong/features/training_plan/domain/plan_generator.dart';
import 'package:pacekeong/features/training_plan/domain/training_session.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Adaptive Training Plan & Race Strategy engine', () {
    test(
      'computeAdaptiveStatus switches between progress, hold, and deload',
      () {
        final deloadLog = WellnessLog(
          id: 'w1',
          logDate: DateTime(2026, 12, 16),
          tsbForm: -22,
        );
        final holdLog = WellnessLog(
          id: 'w2',
          logDate: DateTime(2026, 12, 16),
          tsbForm: -10,
        );
        final freshLog = WellnessLog(
          id: 'w3',
          logDate: DateTime(2026, 12, 16),
          tsbForm: 4,
        );

        expect(
          computeAdaptiveStatus(latestWellness: deloadLog),
          AdaptiveStatus.deload,
        );
        expect(
          computeAdaptiveStatus(latestWellness: holdLog),
          AdaptiveStatus.hold,
        );
        expect(
          computeAdaptiveStatus(latestWellness: freshLog),
          AdaptiveStatus.progress,
        );
      },
    );

    test('generateRollingTrainingBlock scales down volume on deload', () {
      final goal = RaceGoal(
        id: 'goal-hm',
        raceName: 'JAKIM 2027 HM',
        raceDate: DateTime(2027, 6, 13),
        targetDistanceKm: 21.1,
        targetTimeSec: 10500,
      );
      final start = DateTime(2026, 12, 14); // Monday

      final progressPlan = generateRollingTrainingBlock(
        goal: goal,
        status: AdaptiveStatus.progress,
        startFrom: start,
      );
      final deloadPlan = generateRollingTrainingBlock(
        goal: goal,
        status: AdaptiveStatus.deload,
        startFrom: start,
      );

      final progressKm = progressPlan
          .where((s) => s.targetDistanceKm != null)
          .fold<double>(0, (sum, s) => sum + s.targetDistanceKm!);
      final deloadKm = deloadPlan
          .where((s) => s.targetDistanceKm != null)
          .fold<double>(0, (sum, s) => sum + s.targetDistanceKm!);

      expect(progressPlan.length, 16); // 4 sessions/wk × 4 wks
      expect(deloadKm, lessThan(progressKm));
      expect(
        progressPlan.any((s) => s.sessionType == SessionType.strength),
        isTrue,
      );
    });

    test('buildRaceStrategy computes negative splits and COT margin', () {
      final goal = RaceGoal(
        id: 'goal-hm',
        raceName: 'JAKIM 2027 HM',
        raceDate: DateTime(2027, 6, 13),
        targetDistanceKm: 21.1,
        targetTimeSec: 10500, // 2:55:00
        cutOffTimeSec: 12600, // 3:30:00
      );

      final strategy = buildRaceStrategy(goal);

      expect(strategy.beatsCutOff, isTrue);
      expect(strategy.marginBeforeCotSec, 2100); // +35 min
      expect(strategy.segments.length, 4);
      expect(
        strategy.segments.first.targetPaceSecKm,
        greaterThan(strategy.segments.last.targetPaceSecKm),
      );
      expect(strategy.fuelingPlan.length, greaterThanOrEqualTo(3));
    });
  });

  group('Training Plan, Workout Push, Race Strategy & Strength widget flows', () {
    final mockGoal = RaceGoal(
      id: 'goal-hm',
      raceName: 'JAKIM 2027 Half Marathon',
      raceDate: DateTime(2027, 6, 13),
      targetDistanceKm: 21.1,
      targetTimeSec: 10500,
      cutOffTimeSec: 12600,
    );

    final mockSessions = <TrainingSession>[
      TrainingSession(
        id: 'sess-1',
        goalId: 'goal-hm',
        scheduledDate: DateTime.now(),
        phase: TrainingPhase.base,
        sessionType: SessionType.easy,
        title: 'Zone 2 Aerobic Base',
        targetDistanceKm: 7.5,
        targetHrMin: 132,
        targetHrMax: 148,
        status: SessionStatus.upcoming,
        steps: const [
          WorkoutStep(
            phase: 'Warmup',
            title: 'Relaxed Jog',
            distanceKm: 1.5,
            hrZone: 'Z1',
            targetHrMin: 115,
            targetHrMax: 131,
          ),
          WorkoutStep(
            phase: 'Main Set',
            title: 'Steady Aerobic Z2',
            distanceKm: 5.0,
            hrZone: 'Z2',
            targetHrMin: 132,
            targetHrMax: 148,
          ),
        ],
      ),
      TrainingSession(
        id: 'sess-2',
        goalId: 'goal-hm',
        scheduledDate: DateTime.now().add(const Duration(days: 2)),
        phase: TrainingPhase.base,
        sessionType: SessionType.strength,
        title: 'Runner Strength & Mobility',
        status: SessionStatus.upcoming,
      ),
    ];

    testWidgets(
      'navigates Plan -> Workout Push (C2), Race Strategy (C5), and Strength Checklist (C6)',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeRaceGoalProvider.overrideWith((ref) async => mockGoal),
              trainingSessionsProvider.overrideWith(
                (ref) async => mockSessions,
              ),
              wellnessLogsProvider.overrideWith((ref) async => const []),
              activitiesListProvider.overrideWith(
                (ref) async => <RunningActivity>[
                  RunningActivity(
                    id: 'run-imu',
                    title: 'Morning Run',
                    startedAt: DateTime.now(),
                    distanceKm: 6.0,
                    durationSec: 3000,
                    balanceLeftPct: 48.0,
                    activityType: ActivityType.run,
                    isIndoor: false,
                  ),
                ],
              ),
              shoesListProvider.overrideWith((ref) async => const <Shoe>[]),
            ],
            child: const PaceKeongApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Plan tab
        await tester.tap(find.text('Plan'));
        await tester.pumpAndSettle();

        expect(find.text('ADAPTIVE PLAN · STATUS: PROGRESS'), findsOneWidget);
        expect(find.text('Zone 2 Aerobic Base'), findsOneWidget);

        // Open Workout Detail & Push to Watch (C2)
        await tester.tap(find.text('Zone 2 Aerobic Base'));
        await tester.pumpAndSettle();

        expect(find.text('Workout Detail'), findsOneWidget);
        expect(find.text('STRUCTURED WORKOUT STEPS'), findsOneWidget);
        expect(find.text('Send to Huawei Watch Fit 5'), findsOneWidget);
        expect(
          find.textContaining('Huawei Health → Exercise → Courses'),
          findsOneWidget,
        );

        await tester.pageBack();
        await tester.pumpAndSettle();

        // Open Race Strategy & Fueling (C5)
        await tester.tap(find.text('Race Strategy'));
        await tester.pumpAndSettle();
        expect(find.text('Race Strategy & Fueling'), findsOneWidget);
        expect(find.text('+35m vs COT'), findsOneWidget);
        expect(find.text('NEGATIVE-SPLIT PACING PLAN'), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();

        // Open Strength & Mobility Checklist (C6)
        await tester.tap(find.text('Strength Drills'));
        await tester.pumpAndSettle();
        expect(find.text('Strength & Mobility'), findsOneWidget);
        expect(find.text('0 / 4 Done'), findsOneWidget);
        expect(
          find.text('TAILORED TO YOUR WATCH RUNNING FORM'),
          findsOneWidget,
        );

        await tester.tap(find.text('Single-Leg Glute Bridge'));
        await tester.pumpAndSettle();
        expect(find.text('1 / 4 Done'), findsOneWidget);
      },
    );
  });
}
