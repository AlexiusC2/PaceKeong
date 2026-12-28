import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pacekeong/app.dart';
import 'package:pacekeong/core/theme/app_tokens.dart';
import 'package:pacekeong/features/activities/data/activities_repository.dart';
import 'package:pacekeong/features/activities/domain/running_activity.dart';
import 'package:pacekeong/features/ai_coach/data/ai_coach_repository.dart';
import 'package:pacekeong/features/ai_coach/domain/ai_coach_models.dart';
import 'package:pacekeong/features/ai_coach/presentation/ai_coach_chat_screen.dart';
import 'package:pacekeong/features/dashboard/data/dashboard_repository.dart';
import 'package:pacekeong/features/dashboard/domain/race_goal.dart';
import 'package:pacekeong/features/dashboard/domain/wellness_log.dart';
import 'package:pacekeong/features/onboarding/presentation/onboarding_screen.dart';
import 'package:pacekeong/features/shoes/data/shoes_repository.dart';
import 'package:pacekeong/features/shoes/domain/shoe.dart';
import 'package:pacekeong/features/sync/data/intervals_sync_repository.dart';
import 'package:pacekeong/features/training_plan/domain/plan_generator.dart';
import 'package:pacekeong/features/training_plan/domain/training_session.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('BYOK AI Coach & Daily Runner domain models', () {
    test('AiCoachSettings and AiCoachMessage parse maps safely', () {
      final settings = AiCoachSettings.fromMap({
        'model_id': 'gemini-3.5-flash-lite',
        'is_connected': true,
        'preferred_language': 'id',
        'last_used_at': '2026-12-28T09:00:00Z',
      });
      expect(settings.model, AiCoachModel.gemini35FlashLite);
      expect(settings.isConnected, isTrue);
      expect(settings.preferredLanguage, 'id');
      expect(settings.lastUsedAt, isNotNull);

      final fallback = AiCoachModel.fromId('unknown-model');
      expect(fallback, AiCoachModel.gemini4Hydrogen);

      final msg = AiCoachMessage.fromMap({
        'id': 'm-1',
        'activity_id': 'act-1',
        'role': 'assistant',
        'content': 'Cardiac drift 6.2% cukup terkendali untuk lari pagi.',
        'model_id': 'gemini-4-hydrogen',
        'created_at': '2026-12-28T09:01:00Z',
      });
      expect(msg.isAssistant, isTrue);
      expect(msg.isUser, isFalse);
      expect(msg.activityId, 'act-1');
      expect(msg.model, AiCoachModel.gemini4Hydrogen);
    });

    test('RaceGoal daily fitness generates rolling non-taper block', () {
      final daily = RaceGoal.dailyFitnessPreview(weeklyTargetKm: 25.0);
      expect(daily.isDailyFitness, isTrue);

      final drafts = generateRollingTrainingBlock(
        goal: daily,
        status: AdaptiveStatus.progress,
        startFrom: DateTime(2026, 12, 28),
        weeks: 4,
      );
      expect(drafts, isNotEmpty);
      expect(
        drafts.every(
          (d) =>
              d.phase == TrainingPhase.base ||
              d.phase == TrainingPhase.endurance,
        ),
        isTrue,
      );
      final map = drafts.first.toInsertMap(userId: 'u-1');
      expect(map.containsKey('goal_id'), isFalse);
    });

    test(
      'RaceGoal explicit focusType prevents false positives and negatives',
      () {
        final fitnessRace = RaceGoal.fromMap({
          'id': 'g-race',
          'race_name': 'Jakarta Fitness Run 10K',
          'race_date': '2027-05-01',
          'target_distance_km': 10.0,
          'target_time_sec': 3600,
          'focus_type': 'race',
        });
        final customDaily = RaceGoal.fromMap({
          'id': 'g-daily',
          'race_name': 'Lari Pagi Konsisten',
          'race_date': '2027-12-28',
          'target_distance_km': 25.0,
          'target_time_sec': 9750,
          'focus_type': 'daily',
        });

        expect(fitnessRace.isDailyFitness, isFalse);
        expect(customDaily.isDailyFitness, isTrue);
      },
    );

    test(
      'buildRaceStrategy handles 1.5K and 5K safely and plans stop at raceDate',
      () {
        final shortRace = RaceGoal(
          id: 'g-short',
          raceName: 'Fun Run 1.5K',
          raceDate: DateTime(2027, 1, 5),
          targetDistanceKm: 1.5,
          targetTimeSec: 540,
        );
        final fiveK = RaceGoal(
          id: 'g-5k',
          raceName: 'Parkrun 5K',
          raceDate: DateTime(2027, 1, 5),
          targetDistanceKm: 5.0,
          targetTimeSec: 1650,
        );

        final shortPlan = buildRaceStrategy(shortRace);
        expect(shortPlan.segments.length, 2);

        final fiveKPlan = buildRaceStrategy(fiveK);
        expect(fiveKPlan.effectiveCotSec, 2700);
        expect(fiveKPlan.segments, isNotEmpty);

        final block = generateRollingTrainingBlock(
          goal: fiveK,
          status: AdaptiveStatus.progress,
          startFrom: DateTime(2026, 12, 28),
          weeks: 4,
        );
        expect(
          block.every((d) => !d.scheduledDate.isAfter(DateTime(2027, 1, 5))),
          isTrue,
        );
      },
    );

    testWidgets(
      'bottomSafeAreaPadding clears Android 3-button nav even when padding.bottom is zero',
      (tester) async {
        double modalClosed = 0;
        double screenClosed = 0;
        double screenKeyboardOpen = 0;

        await tester.pumpWidget(
          Column(
            children: [
              MediaQuery(
                data: const MediaQueryData(
                  padding: EdgeInsets.zero,
                  viewPadding: EdgeInsets.only(bottom: 48),
                  viewInsets: EdgeInsets.zero,
                ),
                child: Builder(
                  builder: (context) {
                    modalClosed = bottomSafeAreaPadding(context, extra: 24);
                    screenClosed = screenBottomSafeAreaPadding(
                      context,
                      extra: 16,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
              MediaQuery(
                data: const MediaQueryData(
                  padding: EdgeInsets.zero,
                  viewPadding: EdgeInsets.only(bottom: 48),
                  viewInsets: EdgeInsets.only(bottom: 300),
                ),
                child: Builder(
                  builder: (context) {
                    screenKeyboardOpen = screenBottomSafeAreaPadding(
                      context,
                      extra: 8,
                    );
                    return const SizedBox.shrink();
                  },
                ),
              ),
            ],
          ),
        );

        expect(modalClosed, 72);
        expect(screenClosed, 64);
        expect(screenKeyboardOpen, 8);
      },
    );
  });

  group('BYOK AI Coach & Daily Runner widget flows', () {
    final sampleRun = RunningActivity(
      id: 'run-daily-1',
      title: 'Morning Easy 6K',
      startedAt: DateTime.now().subtract(const Duration(hours: 3)),
      distanceKm: 6.25,
      durationSec: 2420,
      avgPaceSecKm: 387,
      avgHr: 144,
      avgCadence: 171,
      cardiacDriftPct: 4.8,
      activityType: ActivityType.run,
      isIndoor: false,
    );

    testWidgets(
      'AI Coach renders E5 BYOK opt-in and opens M7 key sheet with validation',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              aiCoachSettingsProvider.overrideWith(
                (ref) async => const AiCoachSettings(isConnected: false),
              ),
              aiCoachMessagesProvider.overrideWith((ref) async => const []),
              activitiesListProvider.overrideWith((ref) async => [sampleRun]),
            ],
            child: const MaterialApp(home: AiCoachChatScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Your Personal Running Coach (BYOK)'), findsOneWidget);
        expect(find.text('Configure My Gemini API Key'), findsOneWidget);

        await tester.ensureVisible(find.text('Configure My Gemini API Key'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Configure My Gemini API Key'));
        await tester.pumpAndSettle();

        expect(find.text('Connect Personal Gemini Key'), findsOneWidget);
        expect(find.text('Gemini 4 Hydrogen'), findsOneWidget);
        expect(find.text('Gemini 3.5 Flash-Lite'), findsOneWidget);

        await tester.ensureVisible(find.text('Verify & Encrypt Gemini Key'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Verify & Encrypt Gemini Key'));
        await tester.pumpAndSettle();

        expect(
          find.text(
            'Paste your personal Gemini API Key from Google AI Studio.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'AI Coach renders C7 grounded chat with run context and bubbles when connected',
      (tester) async {
        final mockMessages = [
          AiCoachMessage(
            id: 'm1',
            activityId: sampleRun.id,
            role: 'user',
            content: 'Analisis lari terakhir saya',
            modelId: AiCoachModel.gemini4Hydrogen.id,
            createdAt: DateTime(2026, 12, 28, 8, 0),
          ),
          AiCoachMessage(
            id: 'm2',
            activityId: sampleRun.id,
            role: 'assistant',
            content: 'Pace 6\'27"/km dengan drift 4.8% menunjukkan Z2 solid.',
            modelId: AiCoachModel.gemini4Hydrogen.id,
            createdAt: DateTime(2026, 12, 28, 8, 1),
          ),
        ];

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              aiCoachSettingsProvider.overrideWith(
                (ref) async => const AiCoachSettings(
                  isConnected: true,
                  model: AiCoachModel.gemini4Hydrogen,
                ),
              ),
              aiCoachMessagesProvider.overrideWith((ref) async => mockMessages),
              activitiesListProvider.overrideWith((ref) async => [sampleRun]),
            ],
            child: MaterialApp(
              home: AiCoachChatScreen(initialActivityId: sampleRun.id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gemini 4 Hydrogen'), findsOneWidget);
        expect(find.textContaining('Morning Easy 6K'), findsOneWidget);
        expect(find.text('Analisis lari terakhir saya'), findsOneWidget);
        expect(
          find.textContaining('Pace 6\'27"/km dengan drift 4.8%'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'Dashboard renders Daily Runner Hero & Ask AI Coach card without race goal',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              activeRaceGoalProvider.overrideWith((ref) async => null),
              wellnessLogsProvider.overrideWith(
                (ref) async => const <WellnessLog>[],
              ),
              activitiesListProvider.overrideWith((ref) async => [sampleRun]),
              shoesListProvider.overrideWith((ref) async => const <Shoe>[]),
              intervalsConnectionProvider.overrideWith(
                (ref) async => IntervalsConnectionStatus(
                  athleteId: 'i999',
                  watchModel: 'Huawei Watch Fit 5',
                  isConnected: true,
                  lastSyncedAt: DateTime.now(),
                ),
              ),
              aiCoachSettingsProvider.overrideWith(
                (ref) async => const AiCoachSettings(isConnected: true),
              ),
            ],
            child: const PaceKeongApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('DAILY RUNNING FITNESS'), findsOneWidget);
        expect(find.text('KM LAST 30 DAYS'), findsOneWidget);
        expect(find.text('Ask AI Coach'), findsOneWidget);

        await tester.tap(find.text('Profile'));
        await tester.pumpAndSettle();
        expect(find.text('AI Coach (BYOK · Gemini)'), findsOneWidget);
        expect(find.text('Setup Gemini Key'), findsOneWidget);
      },
    );

    testWidgets(
      'Onboarding defaults to Daily Runner weekly goal and toggles to Race Mode',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(child: MaterialApp(home: OnboardingScreen())),
        );
        await tester.pumpAndSettle();

        expect(find.text('Daily Runner'), findsOneWidget);
        expect(find.text('20 km/wk'), findsOneWidget);
        expect(find.text('21.1K HM'), findsOneWidget);

        await tester.tap(find.text('21.1K HM'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Race Date:'), findsOneWidget);
      },
    );
  });
}
