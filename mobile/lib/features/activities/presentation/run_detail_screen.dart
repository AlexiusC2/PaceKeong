import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../shoes/domain/shoe.dart';
import '../data/activities_repository.dart';
import '../domain/running_activity.dart';
import 'post_run_checkin_sheet.dart';
import 'shoe_switcher_sheet.dart';

/// Detailed telemetry view for a synced run (`C1`) with Huawei-first gap-fill actions.
class RunDetailScreen extends ConsumerWidget {
  const RunDetailScreen({super.key, required this.activityId});

  final String activityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activitiesAsync = ref.watch(activitiesListProvider);
    final shoes = ref.watch(shoesListProvider).asData?.value ?? const <Shoe>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Run Detail'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: TextButton.icon(
              onPressed: () => context.push(AppRoutes.shareStudio),
              icon: const Icon(Icons.ios_share_outlined, size: 18),
              label: const Text('Share Run'),
            ),
          ),
        ],
      ),
      body: activitiesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Unable to load run',
          description: error.toString(),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(activitiesListProvider),
        ),
        data: (items) {
          RunningActivity? activity;
          for (final item in items) {
            if (item.id == activityId) {
              activity = item;
              break;
            }
          }

          if (activity == null) {
            return const EmptyStateView(
              icon: Icons.directions_run_outlined,
              title: 'Run not found',
              description:
                  'This activity may have been removed or is not synced yet.',
            );
          }

          Shoe? assignedShoe;
          for (final shoe in shoes) {
            if (shoe.id == activity.shoeId) {
              assignedShoe = shoe;
              break;
            }
          }

          return _RunDetailBody(activity: activity, assignedShoe: assignedShoe);
        },
      ),
    );
  }
}

class _RunDetailBody extends StatelessWidget {
  const _RunDetailBody({required this.activity, required this.assignedShoe});

  final RunningActivity activity;
  final Shoe? assignedShoe;

  Color _driftColor(double drift) {
    if (drift >= 8) {
      return AppColors.statusDanger;
    }
    if (drift >= 5) {
      return AppColors.statusWarning;
    }
    return AppColors.statusSuccess;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListView(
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
                        activity.formattedDate,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (activity.isIndoor)
                      const _Badge(
                        label: 'Indoor / Treadmill',
                        color: AppColors.statusInfo,
                      )
                    else
                      _Badge(
                        label: activity.activityType.label,
                        color: theme.colorScheme.primary,
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  activity.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (activity.locationLabel != null &&
                    activity.locationLabel!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        activity.locationLabel!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      activity.distanceKm.toStringAsFixed(2),
                      style: theme.textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      'km',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (activity.isIndoor && !activity.hasRoute) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.statusInfo.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      'No GPS coordinates detected from Huawei Watch Fit 5. '
                      'Share Studio will use the Splits & HR Card template.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.statusInfo,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _MetricTile(label: 'PACE', value: activity.formattedPace),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricTile(
                label: 'AVG HR',
                value: activity.avgHr != null ? '${activity.avgHr} bpm' : '--',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricTile(
                label: 'CADENCE',
                value: activity.avgCadence != null
                    ? '${activity.avgCadence} spm'
                    : '--',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricTile(
                label: 'TIME',
                value: activity.formattedDuration,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'POST-RUN CHECK-IN (HUAWEI GAP FILL)',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    if (activity.activityType.isRunning)
                      ActionChip(
                        avatar: Icon(
                          Icons.hiking_outlined,
                          size: 18,
                          color: theme.colorScheme.primary,
                        ),
                        label: Text(
                          assignedShoe != null
                              ? 'Shoe: ${assignedShoe!.model} ▾'
                              : 'Assign Shoe ▾',
                        ),
                        onPressed: () async {
                          final updated = await showShoeSwitcherSheet(
                            context,
                            activity: activity,
                          );
                          if (updated == true && context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Run shoe updated and mileage recalculated.',
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ActionChip(
                      avatar: const Icon(Icons.edit_note_outlined, size: 18),
                      label: Text(
                        activity.rpe != null
                            ? 'RPE ${activity.rpe}/10 · Edit Check-in'
                            : 'Add RPE & Notes',
                      ),
                      onPressed: () async {
                        final saved = await showPostRunCheckInSheet(
                          context,
                          activity: activity,
                        );
                        if (saved == true && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Post-run check-in saved.'),
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
                if (activity.feelTags.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final tag in activity.feelTags)
                        Chip(
                          label: Text(tag),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ],
                if (activity.notes != null && activity.notes!.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    activity.notes!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (activity.cardiacDriftPct != null) ...[
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'AEROBIC DECOUPLING (DRIFT)',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      _Badge(
                        label:
                            '${activity.cardiacDriftPct! >= 0 ? '+' : ''}'
                            '${activity.cardiacDriftPct!.toStringAsFixed(1)}%',
                        color: _driftColor(activity.cardiacDriftPct!),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    activity.cardiacDriftPct! >= 8
                        ? 'High cardiac drift detected in the second half. '
                              'Prioritize steady Zone 2 pacing and hydration.'
                        : activity.cardiacDriftPct! >= 5
                        ? 'Moderate drift (5–8%). Good aerobic stimulus; keep '
                              'early kilometers relaxed.'
                        : 'Strong aerobic efficiency (<5% drift). Your heart '
                              'rate stayed steady across the session.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (activity.splits.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'PER-KM SPLITS',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final split in activity.splits)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 48,
                            child: Text(
                              'KM ${split.km}',
                              style: theme.textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              split.formattedPace,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          SizedBox(
                            width: 72,
                            child: Text(
                              split.avgHr != null ? '${split.avgHr} bpm' : '--',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                          if (split.tag != null && split.tag!.isNotEmpty)
                            _Badge(
                              label: split.tag!,
                              color: split.tag!.toLowerCase() == 'surge'
                                  ? AppColors.statusDanger
                                  : split.tag!.toLowerCase() == 'walk'
                                  ? AppColors.statusWarning
                                  : AppColors.statusSuccess,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: 10,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});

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
