import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../shoes/domain/shoe.dart';
import '../../sync/data/intervals_sync_repository.dart';
import '../data/activities_repository.dart';
import '../domain/polyline_decoder.dart';
import '../domain/running_activity.dart';
import 'shoe_switcher_sheet.dart';
import 'widgets/route_polyline_canvas.dart';

/// List of synced Huawei Watch activities with shoe quick-swap and Share Studio access.
class ActivitiesScreen extends ConsumerStatefulWidget {
  const ActivitiesScreen({super.key});

  @override
  ConsumerState<ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends ConsumerState<ActivitiesScreen> {
  bool _isSyncing = false;

  Future<void> _syncNow() async {
    setState(() => _isSyncing = true);
    try {
      final summary = await ref.read(intervalsSyncRepositoryProvider).syncNow();
      ref.invalidate(activitiesListProvider);
      ref.invalidate(shoesListProvider);
      ref.invalidate(intervalsConnectionProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Synced ${summary.syncedActivities} activities and '
              '${summary.syncedWellnessDays} wellness days.',
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _isSyncing = false);
      }
    }
  }

  List<RunningActivity> _applyFilter(
    List<RunningActivity> all,
    ActivityFeedFilter filter,
  ) {
    return switch (filter) {
      ActivityFeedFilter.allRuns =>
        all.where((a) => a.activityType.isRunning).toList(growable: false),
      ActivityFeedFilter.outdoor =>
        all
            .where((a) => a.activityType.isRunning && !a.isIndoor)
            .toList(growable: false),
      ActivityFeedFilter.indoor =>
        all
            .where((a) => a.activityType.isRunning && a.isIndoor)
            .toList(growable: false),
      ActivityFeedFilter.crossTraining =>
        all.where((a) => !a.activityType.isRunning).toList(growable: false),
    };
  }

  @override
  Widget build(BuildContext context) {
    final activitiesAsync = ref.watch(activitiesListProvider);
    final shoes = ref.watch(shoesListProvider).asData?.value ?? const <Shoe>[];
    final filter = ref.watch(activityFeedFilterProvider);
    final shoeMap = {for (final s in shoes) s.id: s};

    return Scaffold(
      appBar: AppBar(
        title: const Text('Runs'),
        actions: [
          IconButton(
            tooltip: 'Sync from Huawei Watch (Intervals.icu)',
            onPressed: _isSyncing ? null : _syncNow,
            icon: _isSyncing
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded),
          ),
          IconButton(
            tooltip: 'Open Run Share Studio',
            onPressed: () => context.push(AppRoutes.shareStudio),
            icon: const Icon(Icons.photo_camera_outlined),
          ),
        ],
      ),
      body: activitiesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Unable to load runs',
          description: error.toString(),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(activitiesListProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return EmptyStateView(
              icon: Icons.directions_run_outlined,
              title: 'No synced runs yet',
              description:
                  'Runs synced from Intervals.icu will appear here with per-km '
                  'splits, heart rate drift, shoe tracking, and shareable '
                  'photo cards.',
              actionLabel: 'Preview Share Studio',
              onAction: () => context.push(AppRoutes.shareStudio),
            );
          }

          final runsOnly = items
              .where((a) => a.activityType.isRunning)
              .toList(growable: false);
          final filtered = _applyFilter(items, filter);

          return RefreshIndicator(
            onRefresh: () => ref.refresh(activitiesListProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _RunningSummaryCard(runs: runsOnly),
                const SizedBox(height: AppSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final option in ActivityFeedFilter.values) ...[
                        ChoiceChip(
                          label: Text(option.label),
                          selected: filter == option,
                          onSelected: (_) => ref
                              .read(activityFeedFilterProvider.notifier)
                              .select(option),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xl,
                    ),
                    child: Center(
                      child: Text(
                        'No activities in "${filter.label}" yet.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  )
                else
                  for (final activity in filtered) ...[
                    _ActivityCard(
                      activity: activity,
                      shoe: activity.shoeId != null
                          ? shoeMap[activity.shoeId]
                          : null,
                      onOpenDetail: () => context.push(
                        AppRoutes.activityDetailPath(activity.id),
                      ),
                      onSwapShoe: activity.activityType.isRunning
                          ? () => showShoeSwitcherSheet(
                              context,
                              activity: activity,
                            )
                          : null,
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

class _RunningSummaryCard extends StatelessWidget {
  const _RunningSummaryCard({required this.runs});

  final List<RunningActivity> runs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalKm = runs.fold<double>(0, (sum, r) => sum + r.distanceKm);
    final totalSec = runs.fold<int>(0, (sum, r) => sum + r.durationSec);
    final avgPaceSec = totalKm > 0 ? (totalSec / totalKm).round() : 0;
    final hrRuns = runs.where((r) => r.avgHr != null).toList(growable: false);
    final avgHr = hrRuns.isEmpty
        ? null
        : (hrRuns.fold<int>(0, (sum, r) => sum + r.avgHr!) / hrRuns.length)
              .round();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SYNCED RUNNING VOLUME (${runs.length} RUNS)',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _SummaryStat(
                  label: 'Total',
                  value: '${totalKm.toStringAsFixed(1)} km',
                ),
                _SummaryStat(label: 'Avg Pace', value: formatPace(avgPaceSec)),
                _SummaryStat(
                  label: 'Avg HR',
                  value: avgHr != null ? '$avgHr bpm' : '--',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value});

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
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.shoe,
    required this.onOpenDetail,
    this.onSwapShoe,
  });

  final RunningActivity activity;
  final Shoe? shoe;
  final VoidCallback onOpenDetail;
  final VoidCallback? onSwapShoe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onOpenDetail,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          activity.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activity.formattedDate,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (activity.isIndoor)
                    const _FeedBadge(
                      label: 'Indoor',
                      color: AppColors.statusInfo,
                    )
                  else if (activity.cardiacDriftPct != null)
                    _FeedBadge(
                      label:
                          'Drift ${activity.cardiacDriftPct! >= 0 ? '+' : ''}'
                          '${activity.cardiacDriftPct!.toStringAsFixed(1)}%',
                      color: activity.cardiacDriftPct! >= 8
                          ? AppColors.statusDanger
                          : activity.cardiacDriftPct! >= 5
                          ? AppColors.statusWarning
                          : AppColors.statusSuccess,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  if (decodePolyline(activity.routePolyline).length >= 2) ...[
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
                    child: Text(
                      '${activity.distanceKm.toStringAsFixed(2)} km  ·  '
                      '${activity.formattedPace}'
                      '${activity.avgHr != null ? '  ·  ${activity.avgHr} bpm' : ''}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (onSwapShoe != null || activity.rpe != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    if (onSwapShoe != null)
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          Icons.hiking_outlined,
                          size: 16,
                          color: theme.colorScheme.primary,
                        ),
                        label: Text(
                          shoe != null ? '${shoe!.model} ▾' : 'Assign Shoe ▾',
                        ),
                        onPressed: onSwapShoe,
                      ),
                    if (activity.rpe != null)
                      Chip(
                        visualDensity: VisualDensity.compact,
                        label: Text('RPE ${activity.rpe}/10'),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedBadge extends StatelessWidget {
  const _FeedBadge({required this.label, required this.color});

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
