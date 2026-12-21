import 'package:flutter/material.dart';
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
import 'package:pacekeong/features/sync/data/auto_sync_controller.dart';
import 'package:pacekeong/features/sync/data/intervals_sync_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Dashboard domain models & auto-sync throttling', () {
    test('RaceGoal calculates countdown days, weeks, and target pace', () {
      final goal = RaceGoal(
        id: 'goal-1',
        raceName: 'JAKIM 2027 Half Marathon',
        raceDate: DateTime(2027, 6, 13),
        targetDistanceKm: 21.1,
        targetTimeSec: 10500, // 2:55:00
      );

      final refDate = DateTime(2026, 12, 16);
      expect(goal.daysRemaining(from: refDate), 179);
      expect(goal.weeksRemaining(from: refDate), 26);
      expect(goal.formattedTargetTime, '2:55:00');
      expect(goal.formattedTargetPace, "8'18\"/km");
    });

    test('WellnessLog derives effective TSB Form and readiness level', () {
      final fresh = WellnessLog(
        id: 'w-1',
        logDate: DateTime(2026, 12, 15),
        ctlFitness: 38.0,
        atlFatigue: 31.0,
      );
      final deload = WellnessLog(
        id: 'w-2',
        logDate: DateTime(2026, 12, 15),
        tsbForm: -24.5,
      );

      expect(fresh.effectiveForm, closeTo(7.0, 1e-6));
      expect(fresh.readinessLevel, ReadinessLevel.fresh);
      expect(deload.readinessLevel, ReadinessLevel.overreaching);
    });

    test('shouldTriggerAutoSync respects 30-minute staleness window', () {
      final now = DateTime.utc(2026, 12, 15, 10, 0);
      final recent = IntervalsConnectionStatus(
        athleteId: 'i1234',
        watchModel: 'Huawei Watch Fit 5',
        isConnected: true,
        lastSyncedAt: now.subtract(const Duration(minutes: 10)),
      );
      final stale = IntervalsConnectionStatus(
        athleteId: 'i1234',
        watchModel: 'Huawei Watch Fit 5',
        isConnected: true,
        lastSyncedAt: now.subtract(const Duration(minutes: 45)),
      );

      expect(shouldTriggerAutoSync(connection: null, now: now), isFalse);
      expect(shouldTriggerAutoSync(connection: recent, now: now), isFalse);
      expect(shouldTriggerAutoSync(connection: stale, now: now), isTrue);
    });

    test('extractEdgeFunctionError surfaces server JSON error messages', () {
      const jsonErr = FunctionException(
        status: 401,
        details: {'error': 'Invalid Intervals.icu Athlete ID or API Key.'},
      );
      const fallbackErr = FunctionException(
        status: 500,
        reasonPhrase: 'Internal Server Error',
      );

      expect(
        extractEdgeFunctionError(jsonErr, 'Fallback'),
        'Invalid Intervals.icu Athlete ID or API Key.',
      );
      expect(
        extractEdgeFunctionError(fallbackErr, 'Watch sync failed'),
        'Watch sync failed (HTTP 500: Internal Server Error)',
      );
    });
  });

  group('Home Dashboard & Fitness Lab widget flows', () {
    final mockGoal = RaceGoal(
      id: 'goal-1',
      raceName: 'JAKIM 2027 Half Marathon',
      raceDate: DateTime.now().add(const Duration(days: 180)),
      targetDistanceKm: 21.1,
      targetTimeSec: 10500,
    );

    final mockWellness = <WellnessLog>[
      WellnessLog(
        id: 'w-1',
        logDate: DateTime.now(),
        restingHr: 51,
        hrvMs: 64,
        sleepHours: 7.6,
        vo2max: 44.5,
        ctlFitness: 36.2,
        atlFatigue: 32.0,
        tsbForm: 4.2,
      ),
      WellnessLog(
        id: 'w-2',
        logDate: DateTime.now().subtract(const Duration(days: 1)),
        restingHr: 53,
        sleepHours: 6.4,
      ),
    ];

    final mockShoes = <Shoe>[
      const Shoe(
        id: 'shoe-1',
        brand: 'ASICS',
        model: 'Novablast 5',
        role: ShoeRole.longRun,
        initialKm: 120,
        currentKm: 245,
        maxKm: 650,
        isActive: true,
        isDefault: true,
      ),
    ];

    final mockActivities = <RunningActivity>[
      RunningActivity(
        id: 'run-1',
        shoeId: 'shoe-1',
        title: 'Morning Aerobic Base',
        startedAt: DateTime.now(),
        distanceKm: 8.5,
        durationSec: 4250,
        avgPaceSecKm: 500,
        avgHr: 146,
        gctMs: 282,
        verticalOscCm: 7.1,
        balanceLeftPct: 48.2,
        activityType: ActivityType.run,
        isIndoor: false,
      ),
    ];

    testWidgets(
      'renders populated Dashboard, opens Fitness Lab, and validates Running Form sheet',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeRaceGoalProvider.overrideWith((ref) async => mockGoal),
              wellnessLogsProvider.overrideWith((ref) async => mockWellness),
              shoesListProvider.overrideWith((ref) async => mockShoes),
              activitiesListProvider.overrideWith(
                (ref) async => mockActivities,
              ),
              intervalsConnectionProvider.overrideWith(
                (ref) async => IntervalsConnectionStatus(
                  athleteId: 'i284910',
                  watchModel: 'Huawei Watch Fit 5',
                  isConnected: true,
                  lastSyncedAt: DateTime.now().subtract(
                    const Duration(minutes: 2),
                  ),
                ),
              ),
            ],
            child: const PaceKeongApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('JAKIM 2027 HALF MARATHON'), findsOneWidget);
        expect(find.text('DAILY READINESS (WATCH)'), findsOneWidget);
        expect(find.text('7.6h'), findsOneWidget);
        expect(find.text('Form +4'), findsOneWidget);

        // Open Fitness & Recovery Lab (B5)
        await tester.tap(find.text('DAILY READINESS (WATCH)'));
        await tester.pumpAndSettle();

        expect(find.text('Fitness & Recovery Lab'), findsOneWidget);
        expect(find.text('TRAINING LOAD (CTL / ATL / FORM)'), findsOneWidget);
        expect(find.text('36.2'), findsOneWidget);

        // Scroll to Huawei Running Form card & verify asymmetry notice
        await tester.drag(find.byType(ListView), const Offset(0, -350));
        await tester.pumpAndSettle();
        expect(find.text('HUAWEI RUNNING FORM (IMU 6-AXIS)'), findsOneWidget);
        expect(find.text('282 ms'), findsOneWidget);
        expect(find.textContaining('asymmetry detected'), findsOneWidget);

        // Open Log Huawei Running Form sheet (M4) and check live L/R calculation
        await tester.tap(find.text('Update Running Form'));
        await tester.pumpAndSettle();

        expect(find.text('Log Huawei Running Form'), findsOneWidget);
        expect(find.text('Right foot auto-calculated: 51.8%'), findsOneWidget);

        // Enter new Left Foot Balance and verify live Right Foot update
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Left Foot Balance (%)'),
          '49.3',
        );
        await tester.pumpAndSettle();
        expect(find.text('Right foot auto-calculated: 50.7%'), findsOneWidget);
      },
    );
  });
}
