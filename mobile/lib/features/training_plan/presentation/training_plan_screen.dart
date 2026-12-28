import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../dashboard/domain/race_goal.dart';
import '../../shoes/data/shoes_repository.dart';
import '../data/training_plan_repository.dart';
import '../domain/training_session.dart';

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Weekly training schedule and multi-phase adaptive race preparation view (`B2`).
class TrainingPlanScreen extends ConsumerStatefulWidget {
  const TrainingPlanScreen({super.key});

  @override
  ConsumerState<TrainingPlanScreen> createState() => _TrainingPlanScreenState();
}

class _TrainingPlanScreenState extends ConsumerState<TrainingPlanScreen> {
  bool _isGenerating = false;

  Future<void> _generatePlan(RaceGoal goal) async {
    setState(() => _isGenerating = true);
    try {
      final status = ref.read(adaptiveStatusProvider);
      final defaultShoe = ref.read(defaultShoeProvider);
      final created = await ref
          .read(trainingPlanRepositoryProvider)
          .generateAndSavePlan(
            goal: goal,
            status: status,
            defaultShoeId: defaultShoe?.id,
          );
      if (!mounted) return;
      ref.invalidate(trainingSessionsProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Generated ${created.length} structured sessions for ${goal.raceName}.',
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _isGenerating = false);
      }
    }
  }

  Color _statusColor(AdaptiveStatus status) {
    return switch (status) {
      AdaptiveStatus.progress => AppColors.statusSuccess,
      AdaptiveStatus.hold => AppColors.statusWarning,
      AdaptiveStatus.deload => AppColors.statusDanger,
    };
  }

  String _formatSessionDate(DateTime date) {
    final wd = _weekdays[date.weekday - 1];
    final mo = _months[date.month - 1];
    return '$wd, $mo ${date.day}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sessionsAsync = ref.watch(trainingSessionsProvider);
    final goalAsync = ref.watch(activeRaceGoalProvider);
    final goal = goalAsync.asData?.value;
    final adaptiveStatus = ref.watch(adaptiveStatusProvider);
    final effectiveGoal = goal ?? RaceGoal.dailyFitnessPreview();
    final hasRaceGoal = goal != null && !goal.isDailyFitness;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Training Plan'),
        actions: [
          IconButton(
            tooltip: 'Regenerate Adaptive Plan',
            onPressed: _isGenerating || goalAsync.isLoading
                ? null
                : () => _generatePlan(effectiveGoal),
            icon: _isGenerating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_fix_high_rounded),
          ),
          IconButton(
            tooltip: hasRaceGoal
                ? 'Race Strategy & Fueling'
                : 'Set a Target Race',
            onPressed: () => context.push(
              hasRaceGoal ? AppRoutes.raceStrategy : AppRoutes.onboarding,
            ),
            icon: const Icon(Icons.flag_outlined),
          ),
        ],
      ),
      body: sessionsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Unable to load training plan',
          description: error.toString(),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(trainingSessionsProvider),
        ),
        data: (sessions) {
          if (sessions.isEmpty) {
            return EmptyStateView(
              icon: Icons.calendar_month_outlined,
              title: 'No training plan generated',
              description:
                  'Generate an adaptive weekly running schedule tailored to '
                  'your watch readiness — works for Daily Fitness or race prep '
                  '(5K, 10K, HM, FM).',
              actionLabel: goal != null
                  ? 'Generate Adaptive Plan'
                  : 'Generate Daily Runner Plan',
              onAction: () => _generatePlan(effectiveGoal),
            );
          }

          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          TrainingPhase activePhase = sessions.last.phase;
          for (final session in sessions) {
            if (!session.scheduledDate.isBefore(today)) {
              activePhase = session.phase;
              break;
            }
          }
          final badgeColor = _statusColor(adaptiveStatus);

          return RefreshIndicator(
            onRefresh: () => ref.refresh(trainingSessionsProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'ADAPTIVE PLAN · STATUS: ${adaptiveStatus.code}',
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: badgeColor,
                                  fontWeight: FontWeight.w800,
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
                                activePhase.label,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: badgeColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          adaptiveStatus.summary,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final phase in TrainingPhase.values) ...[
                        ChoiceChip(
                          label: Text(phase.label),
                          selected: activePhase == phase,
                          onSelected: null,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push(
                          hasRaceGoal
                              ? AppRoutes.raceStrategy
                              : AppRoutes.onboarding,
                        ),
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: Text(
                          hasRaceGoal ? 'Race Strategy' : 'Set Race Goal',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            context.push(AppRoutes.strengthMobility),
                        icon: const Icon(
                          Icons.fitness_center_outlined,
                          size: 18,
                        ),
                        label: const Text('Strength Drills'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                for (final session in sessions) ...[
                  _SessionCard(
                    session: session,
                    dateLabel: _formatSessionDate(session.scheduledDate),
                    onTap: () {
                      if (session.sessionType == SessionType.strength) {
                        context.push(AppRoutes.strengthMobility);
                      } else {
                        context.push(AppRoutes.workoutDetailPath(session.id));
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({
    required this.session,
    required this.dateLabel,
    required this.onTap,
  });

  final TrainingSession session;
  final String dateLabel;
  final VoidCallback onTap;

  Color _statusBadgeColor(BuildContext context) {
    if (session.status == SessionStatus.completed) {
      return AppColors.statusSuccess;
    }
    if (session.isToday) {
      return Theme.of(context).colorScheme.primary;
    }
    if (session.sessionType == SessionType.strength) {
      return AppColors.statusInfo;
    }
    return Theme.of(context).colorScheme.onSurfaceVariant;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final badgeColor = _statusBadgeColor(context);
    final badgeText = session.status == SessionStatus.completed
        ? 'Done'
        : session.isToday
        ? 'Today'
        : session.sessionType.label;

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
                      dateLabel,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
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
                      badgeText,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: badgeColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                session.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      [
                        if (session.targetDistanceKm != null)
                          '${session.targetDistanceKm!.toStringAsFixed(1)} km',
                        if (session.targetHrMin != null &&
                            session.targetHrMax != null)
                          'HR ${session.targetHrMin}–${session.targetHrMax} bpm',
                        if (session.sessionType == SessionType.strength)
                          'Interactive Checklist · 4 Drills',
                      ].join('  ·  '),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (session.isPushedToWatch)
                    const Icon(
                      Icons.watch_rounded,
                      size: 16,
                      color: AppColors.statusInfo,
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
