import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pacekeong/app.dart';
import 'package:pacekeong/features/activities/data/activities_repository.dart';
import 'package:pacekeong/features/activities/domain/running_activity.dart';
import 'package:pacekeong/features/shoes/data/shoes_repository.dart';
import 'package:pacekeong/features/shoes/domain/shoe.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Domain models', () {
    test('Shoe computes wear fraction, remaining km, and retirement state', () {
      final shoe = Shoe.fromMap({
        'id': 'shoe-1',
        'brand': 'ASICS',
        'model': 'Novablast 5',
        'role': 'long_run',
        'initial_km': 120,
        'current_km': 510,
        'max_km': 600,
        'is_active': true,
        'is_default': true,
      });

      expect(shoe.fullName, 'ASICS Novablast 5');
      expect(shoe.role, ShoeRole.longRun);
      expect(shoe.wearPercent, 85);
      expect(shoe.remainingKm, 90);
      expect(shoe.isNearRetirement, isTrue);
      expect(shoe.isOverMax, isFalse);
    });

    test('RunningActivity parses splits, tags, and formats pace/duration', () {
      final activity = RunningActivity.fromMap({
        'id': 'act-1',
        'shoe_id': 'shoe-1',
        'title': 'Morning Long Run',
        'started_at': '2026-12-10T06:15:00Z',
        'distance_km': 10.53,
        'duration_sec': 5294,
        'avg_pace_sec_km': 503,
        'avg_hr': 152,
        'cardiac_drift_pct': 9.2,
        'activity_type': 'run',
        'is_indoor': false,
        'location_label': 'Monas - GBK, Jakarta',
        'feel_tags': ['Hot & Humid'],
        'rpe': 7,
        'splits_json': [
          {'km': 1, 'pace_sec_km': 510, 'avg_hr': 140, 'tag': 'Steady'},
          {'km': 9, 'pace_sec_km': 460, 'avg_hr': 168, 'tag': 'Surge'},
        ],
      });

      expect(activity.activityType, ActivityType.run);
      expect(activity.activityType.isRunning, isTrue);
      expect(activity.formattedPace, "8'23\"/km");
      expect(activity.formattedDuration, '1:28:14');
      expect(activity.splits.length, 2);
      expect(activity.splits.last.tag, 'Surge');
      expect(activity.needsCheckIn, isFalse);
    });
  });

  group('Huawei-first Shoe Closet & Runs Feed widget flows', () {
    final mockShoes = <Shoe>[
      const Shoe(
        id: 'shoe-1',
        brand: 'ASICS',
        model: 'Novablast 5',
        role: ShoeRole.longRun,
        initialKm: 120,
        currentKm: 245.5,
        maxKm: 650,
        isActive: true,
        isDefault: true,
      ),
      const Shoe(
        id: 'shoe-2',
        brand: 'Dynafish',
        model: 'Xiaonian',
        role: ShoeRole.tempo,
        initialKm: 0,
        currentKm: 82,
        maxKm: 550,
        isActive: true,
        isDefault: false,
      ),
    ];

    final mockActivities = <RunningActivity>[
      RunningActivity(
        id: 'act-1',
        shoeId: 'shoe-1',
        title: 'Morning Long Run · Monas–GBK',
        startedAt: DateTime(2026, 12, 10, 6, 15),
        distanceKm: 10.53,
        durationSec: 5294,
        avgPaceSecKm: 503,
        avgHr: 152,
        avgCadence: 168,
        cardiacDriftPct: 9.2,
        activityType: ActivityType.run,
        isIndoor: false,
        locationLabel: 'Monas – GBK, Jakarta',
        rpe: 7,
        feelTags: const ['Hot & Humid'],
        splits: const [
          ActivitySplit(km: 1, paceSecKm: 510, avgHr: 141, tag: 'Steady'),
          ActivitySplit(km: 9, paceSecKm: 465, avgHr: 168, tag: 'Surge'),
        ],
      ),
      RunningActivity(
        id: 'act-2',
        shoeId: 'shoe-2',
        title: 'Treadmill Tempo',
        startedAt: DateTime(2026, 12, 9, 18, 30),
        distanceKm: 5.2,
        durationSec: 2548,
        avgPaceSecKm: 490,
        avgHr: 148,
        activityType: ActivityType.treadmill,
        isIndoor: true,
      ),
      RunningActivity(
        id: 'act-3',
        title: 'Core & Glute Strength',
        startedAt: DateTime(2026, 12, 8, 19, 0),
        distanceKm: 0,
        durationSec: 1800,
        activityType: ActivityType.strength,
        isIndoor: true,
      ),
    ];

    testWidgets(
      'displays default shoe rotation and validates Add Running Shoe sheet',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              shoesListProvider.overrideWith((ref) async => mockShoes),
              activitiesListProvider.overrideWith(
                (ref) async => mockActivities,
              ),
            ],
            child: const PaceKeongApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Shoes'));
        await tester.pumpAndSettle();

        expect(find.text('Default Shoe: ASICS Novablast 5'), findsOneWidget);
        expect(find.text('★ Default Shoe'), findsOneWidget);
        expect(find.text('Set Default'), findsOneWidget);

        await tester.tap(find.text('Add Shoe'));
        await tester.pumpAndSettle();
        expect(find.text('Add Running Shoe'), findsOneWidget);

        await tester.ensureVisible(find.text('Save Shoe to Closet'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save Shoe to Closet'));
        await tester.pumpAndSettle();
        expect(find.text('Enter brand.'), findsOneWidget);
        expect(find.text('Enter model.'), findsOneWidget);
      },
    );

    testWidgets(
      'filters Runs Feed, opens Shoe Switcher, Run Detail, and Post-Run Check-in',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              shoesListProvider.overrideWith((ref) async => mockShoes),
              activitiesListProvider.overrideWith(
                (ref) async => mockActivities,
              ),
            ],
            child: const PaceKeongApp(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Runs'));
        await tester.pumpAndSettle();

        expect(find.text('Morning Long Run · Monas–GBK'), findsOneWidget);
        expect(find.text('Treadmill Tempo'), findsOneWidget);
        expect(find.text('Core & Glute Strength'), findsNothing);

        // Filter to Indoor runs only
        await tester.tap(find.widgetWithText(ChoiceChip, 'Indoor'));
        await tester.pumpAndSettle();
        expect(find.text('Treadmill Tempo'), findsOneWidget);
        expect(find.text('Morning Long Run · Monas–GBK'), findsNothing);

        // Filter to Walks & Strength
        await tester.tap(find.widgetWithText(ChoiceChip, 'Walks & Strength'));
        await tester.pumpAndSettle();
        expect(find.text('Core & Glute Strength'), findsOneWidget);

        // Return to All Runs and open Per-Run Shoe Switcher (M1)
        await tester.tap(find.widgetWithText(ChoiceChip, 'All Runs'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Novablast 5 ▾'));
        await tester.pumpAndSettle();
        expect(find.text('Change Shoe for This Run'), findsOneWidget);
        expect(find.text('Dynafish Xiaonian'), findsOneWidget);

        // Dismiss sheet and open Run Detail (C1)
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Morning Long Run · Monas–GBK'));
        await tester.pumpAndSettle();

        expect(find.text('Run Detail'), findsOneWidget);
        expect(
          find.text('POST-RUN CHECK-IN (HUAWEI GAP FILL)'),
          findsOneWidget,
        );

        // Open Post-Run Quick Check-in sheet (M3)
        await tester.ensureVisible(find.text('RPE 7/10 · Edit Check-in'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('RPE 7/10 · Edit Check-in'));
        await tester.pumpAndSettle();

        expect(find.text('Post-Run Quick Check-in'), findsOneWidget);
        expect(find.text('Perceived Effort (RPE 1–10)'), findsOneWidget);

        // Dismiss check-in sheet and scroll down to Per-KM Splits
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(ListView).last, const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(find.text('PER-KM SPLITS'), findsOneWidget);
        expect(find.text('KM 9'), findsOneWidget);
      },
    );
  });
}
