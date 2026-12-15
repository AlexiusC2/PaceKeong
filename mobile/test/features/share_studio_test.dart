import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pacekeong/core/theme/app_theme.dart';
import 'package:pacekeong/features/activities/data/activities_repository.dart';
import 'package:pacekeong/features/activities/domain/running_activity.dart';
import 'package:pacekeong/features/activities/presentation/widgets/splits_bar_chart.dart';
import 'package:pacekeong/features/share_studio/data/share_studio_service.dart';
import 'package:pacekeong/features/share_studio/domain/share_card_config.dart';
import 'package:pacekeong/features/share_studio/presentation/share_studio_screen.dart';
import 'package:pacekeong/features/share_studio/presentation/widgets/run_share_canvas.dart';
import 'package:pacekeong/features/shoes/data/shoes_repository.dart';
import 'package:pacekeong/features/shoes/domain/shoe.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('ShareCardConfig serialization and mutations', () {
    test('round-trips toJson and fromJson accurately', () {
      const original = ShareCardConfig(
        template: ShareTemplate.transparentSticker,
        aspectRatio: ShareAspectRatio.portrait4x5,
        typography: ShareTypographyStyle.editorialMono,
        alignment: ShareOverlayAlignment.center,
        backgroundPreset: ShareBackgroundPreset.emeraldTrail,
        accentColorValue: 0xFF28D17C,
        scrimOpacity: 0.65,
        showRoute: true,
        showWatermark: false,
        visibleMetrics: {
          ShareMetricOption.pace,
          ShareMetricOption.shoe,
          ShareMetricOption.rpe,
        },
      );

      final decoded = ShareCardConfig.fromJson(original.toJson());

      expect(decoded.template, ShareTemplate.transparentSticker);
      expect(decoded.aspectRatio, ShareAspectRatio.portrait4x5);
      expect(decoded.typography, ShareTypographyStyle.editorialMono);
      expect(decoded.alignment, ShareOverlayAlignment.center);
      expect(decoded.backgroundPreset, ShareBackgroundPreset.emeraldTrail);
      expect(decoded.accentColorValue, 0xFF28D17C);
      expect(decoded.scrimOpacity, closeTo(0.65, 1e-6));
      expect(decoded.showWatermark, isFalse);
      expect(decoded.visibleMetrics, contains(ShareMetricOption.shoe));
      expect(decoded.visibleMetrics, contains(ShareMetricOption.rpe));
    });

    test('toggleMetric adds and removes metrics cleanly', () {
      const config = ShareCardConfig();
      expect(config.visibleMetrics.contains(ShareMetricOption.shoe), isFalse);

      final withShoe = config.toggleMetric(ShareMetricOption.shoe);
      expect(withShoe.visibleMetrics.contains(ShareMetricOption.shoe), isTrue);

      final removedAgain = withShoe.toggleMetric(ShareMetricOption.shoe);
      expect(
        removedAgain.visibleMetrics.contains(ShareMetricOption.shoe),
        isFalse,
      );
    });
  });

  group('ShareStudioScreen interactive flows', () {
    testWidgets(
      'switches to Transparent PNG Sticker mode, toggles stats, and opens Export sheet',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activitiesListProvider.overrideWith(
                (ref) async => const <RunningActivity>[],
              ),
              shoesListProvider.overrideWith((ref) async => const <Shoe>[]),
              sharePresetsProvider.overrideWith(
                (ref) async => const <SavedSharePreset>[],
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ShareStudioScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(RunShareCanvas), findsOneWidget);
        expect(find.text('FREE · HD'), findsOneWidget);
        expect(find.text('Export & Share HD Card'), findsOneWidget);

        // Switch to free Transparent PNG Sticker template
        await tester.tap(find.widgetWithText(ChoiceChip, 'PNG Sticker'));
        await tester.pumpAndSettle();
        expect(find.text('ALPHA PNG'), findsOneWidget);
        expect(find.text('Export Transparent PNG Sticker'), findsOneWidget);

        // Open Stats tab and toggle Cadence metric
        await tester.tap(find.widgetWithText(ChoiceChip, 'Stats'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilterChip, 'Cadence'));
        await tester.pumpAndSettle();
        expect(find.text('CADENCE'), findsOneWidget);

        // Open Style tab and turn off PaceKeong Logo Watermark
        await tester.tap(find.widgetWithText(ChoiceChip, 'Style'));
        await tester.pumpAndSettle();
        expect(find.text('PACEKEONG'), findsOneWidget);
        await tester.tap(find.widgetWithText(FilterChip, 'Logo Watermark'));
        await tester.pumpAndSettle();
        expect(find.text('PACEKEONG'), findsNothing);

        // Open M6 Export & Share bottom sheet
        await tester.tap(find.text('Export Transparent PNG Sticker'));
        await tester.pumpAndSettle();
        expect(find.text('Export & Share Run Card'), findsOneWidget);
        expect(find.text('Share Transparent Alpha PNG'), findsOneWidget);
      },
    );

    testWidgets(
      'auto-selects Indoor Splits template for treadmill run without GPS',
      (tester) async {
        final indoorRun = RunningActivity(
          id: 'indoor-treadmill-1',
          title: 'Treadmill Tempo',
          startedAt: DateTime(2026, 12, 11, 18, 0),
          distanceKm: 5.2,
          durationSec: 2548,
          avgPaceSecKm: 490,
          avgHr: 148,
          splits: const [
            ActivitySplit(km: 1, paceSecKm: 500, avgHr: 140, tag: 'steady'),
            ActivitySplit(km: 2, paceSecKm: 485, avgHr: 148, tag: 'steady'),
            ActivitySplit(km: 3, paceSecKm: 472, avgHr: 155, tag: 'surge'),
          ],
          activityType: ActivityType.treadmill,
          isIndoor: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activitiesListProvider.overrideWith((ref) async => [indoorRun]),
              shoesListProvider.overrideWith((ref) async => const <Shoe>[]),
              sharePresetsProvider.overrideWith(
                (ref) async => const <SavedSharePreset>[],
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const ShareStudioScreen(
                initialActivityId: 'indoor-treadmill-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('INDOOR · TREADMILL'), findsOneWidget);
        expect(find.byType(SplitsBarChart), findsOneWidget);
      },
    );
  });
}
