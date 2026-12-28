import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../shoes/domain/shoe.dart';
import '../data/training_plan_repository.dart';
import '../domain/training_session.dart';

/// Structured workout view (`C2`) with 1-tap push to Intervals.icu -> Huawei Watch Fit 5.
class WorkoutDetailScreen extends ConsumerStatefulWidget {
  const WorkoutDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<WorkoutDetailScreen> createState() =>
      _WorkoutDetailScreenState();
}

class _WorkoutDetailScreenState extends ConsumerState<WorkoutDetailScreen> {
  bool _isPushing = false;
  bool _isUpdatingStatus = false;

  Future<void> _pushToWatch(TrainingSession session) async {
    setState(() => _isPushing = true);
    try {
      final result = await ref
          .read(trainingPlanRepositoryProvider)
          .pushWorkoutToWatch(session.id);
      ref.invalidate(trainingSessionsProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.huaweiHint)));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _isPushing = false);
      }
    }
  }

  Future<void> _toggleCompleted(TrainingSession session) async {
    setState(() => _isUpdatingStatus = true);
    final nextStatus = session.status == SessionStatus.completed
        ? SessionStatus.upcoming
        : SessionStatus.completed;
    try {
      await ref
          .read(trainingPlanRepositoryProvider)
          .updateSessionStatus(sessionId: session.id, status: nextStatus);
      ref.invalidate(trainingSessionsProvider);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingStatus = false);
      }
    }
  }

  Color _zoneColor(String? zone) {
    final z = (zone ?? '').toUpperCase();
    if (z.startsWith('Z1')) return AppColors.statusInfo;
    if (z.startsWith('Z2')) return AppColors.statusSuccess;
    if (z.startsWith('Z3')) return AppColors.statusWarning;
    if (z.startsWith('Z4') || z.startsWith('Z5')) return AppColors.statusDanger;
    return AppColors.brandPrimary;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sessionsAsync = ref.watch(trainingSessionsProvider);
    final shoes = ref.watch(shoesListProvider).asData?.value ?? const <Shoe>[];

    return Scaffold(
      appBar: AppBar(title: const Text('Workout Detail')),
      body: SafeArea(
        top: false,
        child: sessionsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => EmptyStateView(
            icon: Icons.error_outline,
            title: 'Unable to load workout',
            description: error.toString(),
            actionLabel: 'Retry',
            onAction: () => ref.invalidate(trainingSessionsProvider),
          ),
          data: (items) {
            TrainingSession? session;
            for (final item in items) {
              if (item.id == widget.sessionId) {
                session = item;
                break;
              }
            }
            if (session == null) {
              return const EmptyStateView(
                icon: Icons.event_busy_outlined,
                title: 'Workout not found',
                description: 'This planned session may have been regenerated.',
              );
            }

            Shoe? recommendedShoe;
            for (final shoe in shoes) {
              if (shoe.id == session.recommendedShoeId) {
                recommendedShoe = shoe;
                break;
              }
            }

            return ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                bottomSafeAreaPadding(context, extra: AppSpacing.lg),
              ),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _TagPill(
                              label: session.phase.label,
                              color: theme.colorScheme.primary,
                            ),
                            _TagPill(
                              label: session.sessionType.label,
                              color: AppColors.statusSuccess,
                            ),
                            if (session.isPushedToWatch)
                              const _TagPill(
                                label: 'Pushed to Watch',
                                color: AppColors.statusInfo,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          session.title,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          [
                            if (session.targetDistanceKm != null)
                              '${session.targetDistanceKm!.toStringAsFixed(1)} km',
                            if (session.targetHrMin != null &&
                                session.targetHrMax != null)
                              'Target HR ${session.targetHrMin}–${session.targetHrMax} bpm',
                            if (recommendedShoe != null)
                              'Shoe: ${recommendedShoe.fullName}',
                          ].join('  ·  '),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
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
                          'STRUCTURED WORKOUT STEPS',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        for (var i = 0; i < session.steps.length; i++) ...[
                          _StepRow(
                            index: i + 1,
                            step: session.steps[i],
                            zoneColor: _zoneColor(session.steps[i].hrZone),
                          ),
                          if (i < session.steps.length - 1) const Divider(),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (session.sessionType.supportsWatchPush) ...[
                  FilledButton.icon(
                    onPressed: _isPushing ? null : () => _pushToWatch(session!),
                    icon: _isPushing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.watch_rounded),
                    label: Text(
                      session.isPushedToWatch
                          ? 'Re-send to Huawei Watch Fit 5'
                          : 'Send to Huawei Watch Fit 5',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.statusInfo.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'Run sessions only · After pushing via Intervals.icu, open '
                      'Huawei Health → Exercise → Courses to start on Watch Fit 5.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.statusInfo,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                OutlinedButton.icon(
                  onPressed: _isUpdatingStatus
                      ? null
                      : () => _toggleCompleted(session!),
                  icon: Icon(
                    session.status == SessionStatus.completed
                        ? Icons.undo_rounded
                        : Icons.check_circle_outline_rounded,
                  ),
                  label: Text(
                    session.status == SessionStatus.completed
                        ? 'Mark as Upcoming'
                        : 'Mark Session Completed',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.step,
    required this.zoneColor,
  });

  final int index;
  final WorkoutStep step;
  final Color zoneColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: zoneColor.withValues(alpha: 0.16),
            child: Text(
              '$index',
              style: theme.textTheme.labelMedium?.copyWith(
                color: zoneColor,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${step.phase} · ${step.title}',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (step.amountLabel.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    step.amountLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (step.notes != null && step.notes!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    step.notes!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (step.hrZone != null)
            _TagPill(
              label: step.targetHrMin != null && step.targetHrMax != null
                  ? '${step.hrZone} ${step.targetHrMin}–${step.targetHrMax}'
                  : step.hrZone!,
              color: zoneColor,
            ),
        ],
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
