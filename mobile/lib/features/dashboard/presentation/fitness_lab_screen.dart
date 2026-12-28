import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../activities/data/activities_repository.dart';
import '../../activities/domain/running_activity.dart';
import '../data/dashboard_repository.dart';
import '../domain/wellness_log.dart';
import 'log_running_form_sheet.dart';

/// Fitness & Recovery Lab (`B5`) visualizing Huawei TruSense wellness trends,
/// CTL/ATL/TSB training load, and optional Huawei Watch IMU running form.
class FitnessLabScreen extends ConsumerWidget {
  const FitnessLabScreen({super.key});

  Color _readinessColor(ReadinessLevel level) {
    return switch (level) {
      ReadinessLevel.fresh => AppColors.statusInfo,
      ReadinessLevel.optimal => AppColors.statusSuccess,
      ReadinessLevel.fatigued => AppColors.statusWarning,
      ReadinessLevel.overreaching => AppColors.statusDanger,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wellnessAsync = ref.watch(wellnessLogsProvider);
    final activities =
        ref.watch(activitiesListProvider).asData?.value ??
        const <RunningActivity>[];
    final runningActivities = activities
        .where((a) => a.activityType.isRunning)
        .toList(growable: false);

    RunningActivity? latestFormRun;
    for (final run in runningActivities) {
      if (run.gctMs != null ||
          run.verticalOscCm != null ||
          run.balanceLeftPct != null) {
        latestFormRun = run;
        break;
      }
    }
    final targetRunForForm =
        latestFormRun ??
        (runningActivities.isNotEmpty ? runningActivities.first : null);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fitness & Recovery Lab'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: TextButton.icon(
              onPressed: () => context.push(AppRoutes.aiCoach),
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('AI Coach'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: wellnessAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => EmptyStateView(
            icon: Icons.error_outline,
            title: 'Unable to load wellness data',
            description: error.toString(),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(wellnessLogsProvider),
          ),
          data: (logs) {
            if (logs.isEmpty && targetRunForForm == null) {
              return const EmptyStateView(
                icon: Icons.monitor_heart_outlined,
                title: 'No wellness data synced yet',
                description:
                    'Sync your Huawei Watch Fit 5 via Intervals.icu to view '
                    'CTL/ATL Fitness, Sleep, Resting HR, HRV, and VO2Max trends.',
              );
            }

            final latest = logs.isNotEmpty ? logs.first : null;
            final level = latest?.readinessLevel ?? ReadinessLevel.optimal;
            final statusColor = _readinessColor(level);

            return RefreshIndicator(
              onRefresh: () => ref.refresh(wellnessLogsProvider.future),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  bottomSafeAreaPadding(context, extra: AppSpacing.lg),
                ),
                children: [
                  if (latest != null) ...[
                    _TrainingLoadCard(
                      latest: latest,
                      level: level,
                      statusColor: statusColor,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _WellnessTrendCard(logs: logs),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  _RunningFormCard(
                    latestFormRun: latestFormRun,
                    targetRun: targetRunForForm,
                    onLogForm: targetRunForForm == null
                        ? null
                        : () async {
                            final saved = await showLogRunningFormSheet(
                              context,
                              activity: targetRunForForm,
                            );
                            if (saved == true && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Huawei Running Form saved.'),
                                ),
                              );
                            }
                          },
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _TrainingLoadCard extends StatelessWidget {
  const _TrainingLoadCard({
    required this.latest,
    required this.level,
    required this.statusColor,
  });

  final WellnessLog latest;
  final ReadinessLevel level;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final form = latest.effectiveForm;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'TRAINING LOAD (CTL / ATL / FORM)',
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
                    color: statusColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    level.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: _LoadStat(
                    label: 'Fitness (42d)',
                    value: latest.ctlFitness != null
                        ? latest.ctlFitness!.toStringAsFixed(1)
                        : '--',
                    color: AppColors.statusInfo,
                  ),
                ),
                Expanded(
                  child: _LoadStat(
                    label: 'Fatigue (7d)',
                    value: latest.atlFatigue != null
                        ? latest.atlFatigue!.toStringAsFixed(1)
                        : '--',
                    color: AppColors.statusWarning,
                  ),
                ),
                Expanded(
                  child: _LoadStat(
                    label: 'Form (TSB)',
                    value: form != null
                        ? '${form >= 0 ? '+' : ''}${form.toStringAsFixed(1)}'
                        : '--',
                    color: statusColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadStat extends StatelessWidget {
  const _LoadStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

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
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            color: color,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _WellnessTrendCard extends StatelessWidget {
  const _WellnessTrendCard({required this.logs});

  final List<WellnessLog> logs;

  Color _sleepBarColor(double? hours) {
    if (hours == null) return AppColors.lightBorder;
    if (hours >= 7.0) return AppColors.statusSuccess;
    if (hours >= 5.5) return AppColors.statusWarning;
    return AppColors.statusDanger;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final latest = logs.first;
    final last14 = logs.take(14).toList().reversed.toList(growable: false);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HUAWEI TRUSENSE WELLNESS (14D SLEEP)',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            SizedBox(
              height: 64,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final log in last14)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Container(
                          height: log.sleepHours != null
                              ? (log.sleepHours!.clamp(1.0, 10.0) / 10.0) * 56
                              : 6,
                          decoration: BoxDecoration(
                            color: _sleepBarColor(log.sleepHours),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _WellnessItem(
                  label: 'Sleep',
                  value: latest.sleepHours != null
                      ? '${latest.sleepHours!.toStringAsFixed(1)} h'
                      : '--',
                ),
                _WellnessItem(
                  label: 'RHR',
                  value: latest.restingHr != null
                      ? '${latest.restingHr} bpm'
                      : '--',
                ),
                _WellnessItem(
                  label: 'HRV',
                  value: latest.hrvMs != null
                      ? '${latest.hrvMs!.round()} ms'
                      : '--',
                ),
                _WellnessItem(
                  label: 'VO2Max',
                  value: latest.vo2max != null
                      ? latest.vo2max!.toStringAsFixed(1)
                      : '--',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WellnessItem extends StatelessWidget {
  const _WellnessItem({required this.label, required this.value});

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

class _RunningFormCard extends StatelessWidget {
  const _RunningFormCard({
    required this.latestFormRun,
    required this.targetRun,
    required this.onLogForm,
  });

  final RunningActivity? latestFormRun;
  final RunningActivity? targetRun;
  final VoidCallback? onLogForm;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leftBal = latestFormRun?.balanceLeftPct;
    final hasAsymmetry = leftBal != null && (50.0 - leftBal).abs() >= 1.5;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'HUAWEI RUNNING FORM (IMU 6-AXIS)',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              latestFormRun != null
                  ? 'Latest logged from "${latestFormRun!.title}"'
                  : 'Huawei Health does not expose IMU form via API. Copy '
                        'GCT, Vertical Oscillation, and L/R Balance here.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (latestFormRun != null) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _WellnessItem(
                    label: 'Ground Contact',
                    value: latestFormRun!.gctMs != null
                        ? '${latestFormRun!.gctMs} ms'
                        : '--',
                  ),
                  _WellnessItem(
                    label: 'Vertical Osc.',
                    value: latestFormRun!.verticalOscCm != null
                        ? '${latestFormRun!.verticalOscCm!.toStringAsFixed(1)} cm'
                        : '--',
                  ),
                  _WellnessItem(
                    label: 'L / R Balance',
                    value: leftBal != null
                        ? '${leftBal.toStringAsFixed(1)}% / '
                              '${(100 - leftBal).toStringAsFixed(1)}%'
                        : '--',
                  ),
                ],
              ),
              if (hasAsymmetry) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.statusWarning.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    'Mild L/R ground contact asymmetry detected (>1.5%). '
                    'Add single-leg glute bridges and split squats to your strength routine.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.statusWarning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
            if (onLogForm != null) ...[
              const SizedBox(height: AppSpacing.md),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: onLogForm,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(
                    latestFormRun != null
                        ? 'Update Running Form'
                        : 'Log Running Form',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
