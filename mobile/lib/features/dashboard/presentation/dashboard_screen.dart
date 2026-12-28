import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/pacekeong_logo_mark.dart';
import '../../activities/data/activities_repository.dart';
import '../../activities/domain/polyline_decoder.dart';
import '../../activities/domain/running_activity.dart';
import '../../activities/presentation/widgets/route_polyline_canvas.dart';
import '../../ai_coach/data/ai_coach_repository.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../shoes/domain/shoe.dart';
import '../../sync/data/auto_sync_controller.dart';
import '../../sync/data/intervals_sync_repository.dart';
import '../data/dashboard_repository.dart';
import '../domain/race_goal.dart';
import '../domain/wellness_log.dart';

/// Landing tab (`B1`) showing race countdown, Huawei TruSense readiness,
/// weekly load bars, default shoe status, and latest synced run.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  String _syncChipLabel(
    AutoSyncState syncState,
    IntervalsConnectionStatus? connection,
  ) {
    if (syncState.isSyncing) {
      return 'Syncing…';
    }
    if (syncState.status == AutoSyncStatus.error) {
      return 'Sync Failed';
    }
    if (connection == null || !connection.isConnected) {
      return 'Not Synced';
    }
    final syncedAt = connection.lastSyncedAt;
    if (syncedAt == null) {
      return 'Connected';
    }
    final diff = DateTime.now().difference(syncedAt.toLocal());
    if (diff.inMinutes < 1) {
      return 'Synced now';
    }
    if (diff.inMinutes < 60) {
      return 'Synced ${diff.inMinutes}m';
    }
    if (diff.inHours < 24) {
      return 'Synced ${diff.inHours}h';
    }
    return 'Synced ${diff.inDays}d';
  }

  Future<void> _triggerSync(
    BuildContext context,
    WidgetRef ref, {
    bool navigateIfDisconnected = true,
  }) async {
    final connection = ref.read(intervalsConnectionProvider).asData?.value;
    if (connection == null || !connection.isConnected) {
      if (navigateIfDisconnected) {
        context.go(AppRoutes.profile);
      } else {
        ref.invalidate(activeRaceGoalProvider);
        ref.invalidate(activitiesListProvider);
        ref.invalidate(wellnessLogsProvider);
      }
      return;
    }
    final summary = await ref
        .read(autoSyncControllerProvider.notifier)
        .syncNow();
    if (!context.mounted) {
      return;
    }
    final syncState = ref.read(autoSyncControllerProvider);
    final msg = summary != null
        ? 'Synced ${summary.syncedActivities} activities & ${summary.syncedWellnessDays} wellness days.'
        : (syncState.message ?? 'Watch sync failed.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final raceGoalAsync = ref.watch(activeRaceGoalProvider);
    final wellnessAsync = ref.watch(wellnessLogsProvider);
    final activitiesAsync = ref.watch(activitiesListProvider);
    final raceGoal = raceGoalAsync.asData?.value;
    final wellnessLogs = wellnessAsync.asData?.value ?? const <WellnessLog>[];
    final activities =
        activitiesAsync.asData?.value ?? const <RunningActivity>[];
    final defaultShoe = ref.watch(defaultShoeProvider);
    final connection = ref.watch(intervalsConnectionProvider).asData?.value;
    final aiCoachSettings = ref.watch(aiCoachSettingsProvider).asData?.value;
    final syncState = ref.watch(autoSyncControllerProvider);

    final runningActivities = activities
        .where((a) => a.activityType.isRunning)
        .toList(growable: false);
    final hasAnyData =
        raceGoal != null ||
        wellnessLogs.isNotEmpty ||
        runningActivities.isNotEmpty;
    final isInitialLoading =
        !hasAnyData &&
        (raceGoalAsync.isLoading ||
            wellnessAsync.isLoading ||
            activitiesAsync.isLoading);

    final chipLabel = _syncChipLabel(syncState, connection);
    final isConnected = connection?.isConnected ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            PaceKeongLogoMark(size: 30, radius: 8),
            SizedBox(width: AppSpacing.sm),
            Text('PaceKeong'),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: ActionChip(
              visualDensity: VisualDensity.compact,
              avatar: syncState.isSyncing
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(
                      isConnected ? Icons.watch_rounded : Icons.sync_disabled,
                      size: 16,
                      color: syncState.status == AutoSyncStatus.error
                          ? AppColors.statusDanger
                          : isConnected
                          ? AppColors.statusSuccess
                          : Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              label: Text(chipLabel),
              onPressed: syncState.isSyncing
                  ? null
                  : () => _triggerSync(context, ref),
            ),
          ),
        ],
      ),
      body: isInitialLoading
          ? const Center(child: CircularProgressIndicator())
          : hasAnyData
          ? RefreshIndicator(
              onRefresh: () async {
                await _triggerSync(context, ref, navigateIfDisconnected: false);
                if (context.mounted) {
                  ref.invalidate(activeRaceGoalProvider);
                }
              },
              child: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  if (raceGoal != null && !raceGoal.isDailyFitness) ...[
                    _RaceCountdownHero(
                      goal: raceGoal,
                      onTap: () => context.push(AppRoutes.raceStrategy),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ] else ...[
                    _DailyRunnerHero(
                      runs: runningActivities,
                      weeklyTargetKm: raceGoal?.targetDistanceKm ?? 20.0,
                      focusLabel:
                          raceGoal?.raceName ??
                          RaceGoal.dailyFitnessDefaultName,
                      onTap: () => context.push(AppRoutes.onboarding),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _DailyReadinessCard(
                    latest: wellnessLogs.isNotEmpty ? wellnessLogs.first : null,
                    onTap: () => context.push(AppRoutes.fitnessLab),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _AiCoachPromoCard(
                    isConnected: aiCoachSettings?.isConnected ?? false,
                    modelLabel: aiCoachSettings?.model.shortLabel,
                    onTap: () => context.push(AppRoutes.aiCoach),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _WeeklyLoadCard(
                    runs: runningActivities,
                    defaultShoe: defaultShoe,
                    onOpenRuns: () => context.go(AppRoutes.activities),
                    onOpenShoes: () => context.go(AppRoutes.shoes),
                  ),
                  if (runningActivities.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    _LatestRunCard(
                      activity: runningActivities.first,
                      onTap: () => context.push(
                        AppRoutes.activityDetailPath(
                          runningActivities.first.id,
                        ),
                      ),
                      onShare: () => context.push(
                        AppRoutes.shareStudioPath(
                          activityId: runningActivities.first.id,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            )
          : _NewUserChecklistView(
              onOpenProfile: () => context.go(AppRoutes.profile),
              onOpenOnboarding: () => context.push(AppRoutes.onboarding),
              onOpenShoes: () => context.go(AppRoutes.shoes),
              onOpenAiCoach: () => context.push(AppRoutes.aiCoach),
            ),
    );
  }
}

class _NewUserChecklistView extends StatelessWidget {
  const _NewUserChecklistView({
    required this.onOpenProfile,
    required this.onOpenOnboarding,
    required this.onOpenShoes,
    required this.onOpenAiCoach,
  });

  final VoidCallback onOpenProfile;
  final VoidCallback onOpenOnboarding;
  final VoidCallback onOpenShoes;
  final VoidCallback onOpenAiCoach;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              children: [
                const PaceKeongLogoMark(size: 56, radius: 14),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'No training data yet',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Connect Huawei Watch Fit 5 via Intervals.icu to auto-sync '
                  'your daily runs, readiness, shoe mileage, and Strava-style share cards.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onOpenProfile,
                    icon: const Icon(Icons.watch_outlined),
                    label: const Text('Open Profile Setup'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'QUICK START CHECKLIST',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ChecklistStep(
                  step: '1',
                  title: 'Set Running Focus & HR Zones',
                  subtitle:
                      'Daily Runner weekly goal or 5K / 10K / HM / FM race',
                  onTap: onOpenOnboarding,
                ),
                const Divider(),
                _ChecklistStep(
                  step: '2',
                  title: 'Connect Huawei Watch (Free)',
                  subtitle: 'Link Huawei Health → Intervals.icu',
                  onTap: onOpenProfile,
                ),
                const Divider(),
                _ChecklistStep(
                  step: '3',
                  title: 'Add Default Running Shoe',
                  subtitle: 'Auto-tracks mileage since Huawei has no gear tab',
                  onTap: onOpenShoes,
                ),
                const Divider(),
                _ChecklistStep(
                  step: '4',
                  title: 'Enable Personal AI Coach (BYOK)',
                  subtitle:
                      'Optional · Chat using your own free Gemini API Key',
                  onTap: onOpenAiCoach,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChecklistStep extends StatelessWidget {
  const _ChecklistStep({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String step;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
        child: Text(
          step,
          style: theme.textTheme.labelLarge?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      title: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}

class _DailyRunnerHero extends StatelessWidget {
  const _DailyRunnerHero({
    required this.runs,
    required this.weeklyTargetKm,
    required this.focusLabel,
    required this.onTap,
  });

  final List<RunningActivity> runs;
  final double weeklyTargetKm;
  final String focusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startOfWeek = today.subtract(Duration(days: today.weekday - 1));
    final thirtyDaysAgo = today.subtract(const Duration(days: 30));

    var weekKm = 0.0;
    var monthKm = 0.0;
    var monthRuns = 0;
    var paceWeightedSum = 0.0;
    var paceWeightKm = 0.0;
    final activeWeeks = <String>{};

    for (final run in runs) {
      final day = DateTime(
        run.startedAt.year,
        run.startedAt.month,
        run.startedAt.day,
      );
      if (!day.isBefore(startOfWeek)) {
        weekKm += run.distanceKm;
      }
      if (!day.isBefore(thirtyDaysAgo)) {
        monthKm += run.distanceKm;
        monthRuns += 1;
        if (run.avgPaceSecKm != null && run.avgPaceSecKm! > 0) {
          paceWeightedSum += run.avgPaceSecKm! * run.distanceKm;
          paceWeightKm += run.distanceKm;
        }
      }
      final monday = day.subtract(Duration(days: day.weekday - 1));
      activeWeeks.add('${monday.year}-${monday.month}-${monday.day}');
    }

    final avgPaceLabel = paceWeightKm > 0
        ? formatPace((paceWeightedSum / paceWeightKm).round())
        : '--';
    final progress = weeklyTargetKm > 0
        ? (weekKm / weeklyTargetKm).clamp(0.0, 1.0)
        : 0.0;

    return Material(
      color: AppColors.darkBackground,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.darkBorder),
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      focusLabel.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.brandPrimaryDark,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimaryDark.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${weekKm.toStringAsFixed(1)} / ${weeklyTargetKm.round()} km wk',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.brandPrimaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    monthKm.toStringAsFixed(1),
                    style: theme.textTheme.displayMedium?.copyWith(
                      color: AppColors.darkTextPrimary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'KM LAST 30 DAYS',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.darkTextSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: AppColors.darkBorder,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.brandPrimaryDark,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '$monthRuns runs (30d)  ·  ${activeWeeks.length} active wks  ·  Avg $avgPaceLabel',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.darkTextSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RaceCountdownHero extends StatelessWidget {
  const _RaceCountdownHero({required this.goal, required this.onTap});

  final RaceGoal goal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final days = goal.daysRemaining();
    final weeks = goal.weeksRemaining();

    return Material(
      color: AppColors.darkBackground,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.darkBorder),
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      goal.raceName.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.brandPrimaryDark,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimaryDark.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${goal.targetDistanceKm.toStringAsFixed(1)}K',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppColors.brandPrimaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$days',
                    style: theme.textTheme.displayMedium?.copyWith(
                      color: AppColors.darkTextPrimary,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      'DAYS TO RACE · $weeks WKS',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.darkTextSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Goal ${goal.formattedTargetTime}  ·  Target Pace ${goal.formattedTargetPace}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.darkTextSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyReadinessCard extends StatelessWidget {
  const _DailyReadinessCard({required this.latest, required this.onTap});

  final WellnessLog? latest;
  final VoidCallback onTap;

  Color _readinessColor(ReadinessLevel level) {
    return switch (level) {
      ReadinessLevel.fresh => AppColors.statusInfo,
      ReadinessLevel.optimal => AppColors.statusSuccess,
      ReadinessLevel.fatigued => AppColors.statusWarning,
      ReadinessLevel.overreaching => AppColors.statusDanger,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final level = latest?.readinessLevel ?? ReadinessLevel.optimal;
    final badgeColor = _readinessColor(level);
    final form = latest?.effectiveForm;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'DAILY READINESS (WATCH)',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      form != null
                          ? 'Form ${form >= 0 ? '+' : ''}${form.round()}'
                          : 'Fitness Lab',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: badgeColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _MiniMetric(
                    label: 'Sleep',
                    value: latest?.sleepHours != null
                        ? '${latest!.sleepHours!.toStringAsFixed(1)}h'
                        : '--',
                  ),
                  _MiniMetric(
                    label: 'RHR',
                    value: latest?.restingHr != null
                        ? '${latest!.restingHr} bpm'
                        : '--',
                  ),
                  _MiniMetric(
                    label: 'HRV',
                    value: latest?.hrvMs != null
                        ? '${latest!.hrvMs!.round()} ms'
                        : '--',
                  ),
                  _MiniMetric(
                    label: 'VO2Max',
                    value: latest?.vo2max != null
                        ? latest!.vo2max!.toStringAsFixed(1)
                        : '--',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyLoadCard extends StatelessWidget {
  const _WeeklyLoadCard({
    required this.runs,
    required this.defaultShoe,
    required this.onOpenRuns,
    required this.onOpenShoes,
  });

  final List<RunningActivity> runs;
  final Shoe? defaultShoe;
  final VoidCallback onOpenRuns;
  final VoidCallback onOpenShoes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final startOfWeek = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(Duration(days: now.weekday - 1));

    final dailyKm = List<double>.filled(7, 0);
    var weekTotal = 0.0;
    for (final run in runs) {
      final runDay = DateTime(
        run.startedAt.year,
        run.startedAt.month,
        run.startedAt.day,
      );
      final diff = runDay.difference(startOfWeek).inDays;
      if (diff >= 0 && diff < 7) {
        dailyKm[diff] += run.distanceKm;
        weekTotal += run.distanceKm;
      }
    }

    final maxDaily = dailyKm.fold<double>(0, math.max);
    const dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onOpenRuns,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'WEEKLY RUNNING LOAD',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    '${weekTotal.toStringAsFixed(1)} km',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 7; i++)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 46,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Container(
                              width: 24,
                              height: maxDaily > 0 && dailyKm[i] > 0
                                  ? (12 + (dailyKm[i] / maxDaily) * 34)
                                  : 6,
                              decoration: BoxDecoration(
                                color: dailyKm[i] > 0
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.surfaceContainer,
                                borderRadius: BorderRadius.circular(6),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          dayLabels[i],
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              if (defaultShoe != null) ...[
                const SizedBox(height: AppSpacing.sm),
                const Divider(),
                const SizedBox(height: AppSpacing.xs),
                InkWell(
                  onTap: onOpenShoes,
                  child: Row(
                    children: [
                      Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Default Shoe: ${defaultShoe!.fullName} '
                          '(${defaultShoe!.currentKm.toStringAsFixed(0)}/${defaultShoe!.maxKm.toStringAsFixed(0)} km)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 18),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LatestRunCard extends StatelessWidget {
  const _LatestRunCard({
    required this.activity,
    required this.onTap,
    required this.onShare,
  });

  final RunningActivity activity;
  final VoidCallback onTap;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasRoute = decodePolyline(activity.routePolyline).length >= 2;

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'LATEST SYNCED RUN',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onShare,
                    icon: const Icon(Icons.ios_share_outlined, size: 16),
                    label: const Text('Share'),
                  ),
                ],
              ),
              Row(
                children: [
                  if (hasRoute) ...[
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppColors.darkBackground,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: RoutePolylineCanvas(
                        encodedPolyline: activity.routePolyline,
                        strokeColor: AppColors.brandPrimaryDark,
                        strokeWidth: 2.2,
                        padding: 8,
                        showEndpoints: false,
                        showGlow: false,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activity.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${activity.distanceKm.toStringAsFixed(2)} km  ·  '
                          '${activity.formattedPace}'
                          '${activity.avgHr != null ? '  ·  ${activity.avgHr} bpm' : ''}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiCoachPromoCard extends StatelessWidget {
  const _AiCoachPromoCard({
    required this.isConnected,
    required this.onTap,
    this.modelLabel,
  });

  final bool isConnected;
  final String? modelLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: AppColors.darkBackground,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.darkBorder),
          ),
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.brandPrimaryDark.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.brandPrimaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: AppSpacing.sm + 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ask AI Coach',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: AppColors.darkTextPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isConnected
                          ? 'Chat with ${modelLabel ?? 'Gemini 4 Hydrogen'} about your runs & recovery'
                          : 'Connect your free personal Gemini key for 1-on-1 coaching',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.darkTextSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.darkTextSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
