import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pacekeong/core/theme/app_theme.dart';
import 'package:pacekeong/features/activities/data/activities_repository.dart';
import 'package:pacekeong/features/activities/domain/polyline_decoder.dart';
import 'package:pacekeong/features/activities/domain/running_activity.dart';
import 'package:pacekeong/features/activities/presentation/run_detail_screen.dart';
import 'package:pacekeong/features/activities/presentation/widgets/hr_zones_chart.dart';
import 'package:pacekeong/features/activities/presentation/widgets/route_polyline_canvas.dart';
import 'package:pacekeong/features/activities/presentation/widgets/splits_bar_chart.dart';
import 'package:pacekeong/features/shoes/data/shoes_repository.dart';
import 'package:pacekeong/features/shoes/domain/shoe.dart';

const _sampleGooglePolyline = r'_p~iF~ps|U_ulLnnqC_mqNvxq`@';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Polyline decoder and canvas projection', () {
    test('decodes standard Google Encoded Polyline reference coordinates', () {
      final points = decodePolyline(_sampleGooglePolyline);

      expect(points.length, 3);
      expect(points[0].latitude, closeTo(38.5, 1e-4));
      expect(points[0].longitude, closeTo(-120.2, 1e-4));
      expect(points[1].latitude, closeTo(40.7, 1e-4));
      expect(points[1].longitude, closeTo(-120.95, 1e-4));
      expect(points[2].latitude, closeTo(43.252, 1e-4));
      expect(points[2].longitude, closeTo(-126.453, 1e-4));
    });

    test('degrades safely on null, empty, or malformed strings', () {
      expect(decodePolyline(null), isEmpty);
      expect(decodePolyline(''), isEmpty);
      expect(decodePolyline('!!!'), isEmpty);
    });

    test('projects points strictly inside canvas padding bounds', () {
      final points = decodePolyline(_sampleGooglePolyline);
      final offsets = projectRouteToCanvas(
        points,
        const Size(300, 160),
        padding: 16,
      );

      expect(offsets.length, 3);
      for (final o in offsets) {
        expect(o.dx, greaterThanOrEqualTo(15.9));
        expect(o.dx, lessThanOrEqualTo(284.1));
        expect(o.dy, greaterThanOrEqualTo(15.9));
        expect(o.dy, lessThanOrEqualTo(144.1));
      }
    });
  });

  group('Analytics parsers', () {
    test('parseHrZoneSlices handles intervals-sync z*_sec map accurately', () {
      final slices = parseHrZoneSlices({
        'z1_sec': 300,
        'z2_sec': 1500,
        'z3_sec': 900,
        'z4_sec': 300,
        'z5_sec': 0,
      });

      expect(slices.length, 5);
      expect(slices[0].percent, 10);
      expect(slices[1].percent, 50);
      expect(slices[1].seconds, 1500);
      expect(slices[2].percent, 30);
      expect(slices[3].percent, 10);
      expect(slices[4].percent, 0);
    });

    test('ActivitySplit normalizes backend flag values to display tags', () {
      final walkSplit = ActivitySplit.fromMap({
        'km': 7,
        'pace_sec_km': 590,
        'avg_hr': 142,
        'avg_cadence': 146,
        'flag': 'run_walk',
      });
      final surgeSplit = ActivitySplit.fromMap({
        'km': 9,
        'pace_sec_km': 460,
        'flag': 'surge',
      });

      expect(walkSplit.displayTag, 'Walk');
      expect(walkSplit.avgCadence, 146);
      expect(surgeSplit.displayTag, 'Surge');
    });
  });

  group('RunDetailScreen visual analytics', () {
    final outdoorRun = RunningActivity(
      id: 'outdoor-1',
      shoeId: 'shoe-1',
      title: 'Morning Long Run · Monas–GBK',
      startedAt: DateTime(2026, 12, 10, 6, 15),
      distanceKm: 10.53,
      durationSec: 5294,
      avgPaceSecKm: 503,
      avgHr: 152,
      avgCadence: 168,
      elevationGainM: 42,
      cardiacDriftPct: 9.2,
      gctMs: 282,
      verticalOscCm: 7.1,
      balanceLeftPct: 49.3,
      routePolyline: _sampleGooglePolyline,
      hrZones: const {
        'z1_sec': 320,
        'z2_sec': 2850,
        'z3_sec': 1620,
        'z4_sec': 504,
        'z5_sec': 0,
      },
      anomalies: const [
        ActivityAnomaly(
          type: 'pace_surge',
          km: 9,
          message: 'KM 9 was >10% faster than average pace.',
        ),
      ],
      splits: const [
        ActivitySplit(km: 1, paceSecKm: 510, avgHr: 140, tag: 'steady'),
        ActivitySplit(km: 7, paceSecKm: 565, avgHr: 146, tag: 'run_walk'),
        ActivitySplit(km: 9, paceSecKm: 455, avgHr: 168, tag: 'surge'),
      ],
      activityType: ActivityType.run,
      isIndoor: false,
      locationLabel: 'Monas – GBK, Jakarta',
    );

    final indoorRun = RunningActivity(
      id: 'indoor-1',
      title: 'Treadmill Tempo',
      startedAt: DateTime(2026, 12, 9, 18, 30),
      distanceKm: 5.2,
      durationSec: 2548,
      avgPaceSecKm: 490,
      avgHr: 148,
      splits: const [
        ActivitySplit(km: 1, paceSecKm: 500, avgHr: 138, tag: 'steady'),
        ActivitySplit(km: 2, paceSecKm: 485, avgHr: 146, tag: 'steady'),
        ActivitySplit(km: 3, paceSecKm: 470, avgHr: 156, tag: 'surge'),
      ],
      activityType: ActivityType.treadmill,
      isIndoor: true,
    );

    testWidgets(
      'renders route polyline hero, HR zones, anomalies, IMU form, and splits chart',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activitiesListProvider.overrideWith((ref) async => [outdoorRun]),
              shoesListProvider.overrideWith((ref) async => const <Shoe>[]),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const RunDetailScreen(activityId: 'outdoor-1'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RoutePolylineCanvas), findsOneWidget);
        expect(find.text('+42 m'), findsOneWidget);

        await tester.drag(find.byType(ListView), const Offset(0, -450));
        await tester.pumpAndSettle();
        expect(find.text('HEART RATE ZONES DISTRIBUTION'), findsOneWidget);
        expect(find.byType(HrZonesChart), findsOneWidget);
        expect(find.text('COACHING REVIEW & DRIFT'), findsOneWidget);
        expect(
          find.text('KM 9 was >10% faster than average pace.'),
          findsOneWidget,
        );

        await tester.drag(find.byType(ListView), const Offset(0, -550));
        await tester.pumpAndSettle();
        expect(find.text('HUAWEI RUNNING FORM (IMU)'), findsOneWidget);
        expect(find.text('282 ms'), findsOneWidget);
        expect(find.text('PER-KM SPLITS'), findsOneWidget);
        expect(find.byType(SplitsBarChart), findsOneWidget);
        expect(find.text('Walk'), findsOneWidget);
      },
    );

    testWidgets('renders Indoor / Treadmill Splits hero fallback without GPS', (
      tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            activitiesListProvider.overrideWith((ref) async => [indoorRun]),
            shoesListProvider.overrideWith((ref) async => const <Shoe>[]),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const RunDetailScreen(activityId: 'indoor-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(RoutePolylineCanvas), findsNothing);
      expect(find.text('Indoor / Treadmill'), findsOneWidget);
      expect(
        find.text('KM SPLITS & HR PROFILE (NO GPS ROUTE)'),
        findsOneWidget,
      );
      expect(find.byType(SplitsBarChart), findsWidgets);
    });
  });
}
