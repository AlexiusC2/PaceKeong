import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../activities/data/activities_repository.dart';
import '../../activities/domain/running_activity.dart';

class _StrengthDrill {
  const _StrengthDrill({
    required this.id,
    required this.name,
    required this.prescription,
    required this.focus,
  });

  final String id;
  final String name;
  final String prescription;
  final String focus;
}

const _runnerDrills = <_StrengthDrill>[
  _StrengthDrill(
    id: 'glute_bridge',
    name: 'Single-Leg Glute Bridge',
    prescription: '3 sets × 12 reps each side',
    focus: 'Pelvic stability & L/R contact balance',
  ),
  _StrengthDrill(
    id: 'split_squat',
    name: 'Bulgarian Split Squat',
    prescription: '3 sets × 10 reps · Controlled tempo',
    focus: 'Quad & hip power for late-race form',
  ),
  _StrengthDrill(
    id: 'calf_raise',
    name: 'Eccentric Single-Leg Calf Raise',
    prescription: '3 sets × 15 reps · 3s slow lower',
    focus: 'Achilles tendon stiffness & lower GCT',
  ),
  _StrengthDrill(
    id: 'side_plank',
    name: 'Side Plank with Hip Abduction',
    prescription: '3 sets × 30s each side',
    focus: 'Glute medius & knee alignment',
  ),
];

/// Runner strength & mobility checklist (`C6`) linked to Huawei IMU running form.
class StrengthMobilityScreen extends ConsumerStatefulWidget {
  const StrengthMobilityScreen({super.key});

  @override
  ConsumerState<StrengthMobilityScreen> createState() =>
      _StrengthMobilityScreenState();
}

class _StrengthMobilityScreenState
    extends ConsumerState<StrengthMobilityScreen> {
  final Set<String> _completedIds = <String>{};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activities =
        ref.watch(activitiesListProvider).asData?.value ??
        const <RunningActivity>[];

    double? latestLeftBalance;
    for (final act in activities) {
      if (act.balanceLeftPct != null) {
        latestLeftBalance = act.balanceLeftPct;
        break;
      }
    }
    final hasAsymmetry =
        latestLeftBalance != null && (50.0 - latestLeftBalance).abs() >= 1.5;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Strength & Mobility'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.md),
            child: Center(
              child: Text(
                '${_completedIds.length} / ${_runnerDrills.length} Done',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            bottomSafeAreaPadding(context, extra: AppSpacing.lg),
          ),
          children: [
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(AppRadius.md),
                onTap: () => context.push(AppRoutes.fitnessLab),
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TAILORED TO YOUR WATCH RUNNING FORM',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: hasAsymmetry
                              ? AppColors.statusWarning
                              : AppColors.statusSuccess,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        latestLeftBalance != null
                            ? 'Latest L/R Balance: ${latestLeftBalance.toStringAsFixed(1)}% / '
                                  '${(100 - latestLeftBalance).toStringAsFixed(1)}%. '
                                  '${hasAsymmetry ? 'Prioritize single-leg drills below to reduce asymmetry.' : 'Balanced stride — keep twice-weekly strength maintenance.'}'
                            : 'Log optional Huawei Watch IMU metrics in Fitness Lab to '
                                  'personalize corrective strength drills.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final drill in _runnerDrills) ...[
              Card(
                child: CheckboxListTile(
                  value: _completedIds.contains(drill.id),
                  onChanged: (checked) {
                    setState(() {
                      if (checked == true) {
                        _completedIds.add(drill.id);
                      } else {
                        _completedIds.remove(drill.id);
                      }
                    });
                  },
                  title: Text(
                    drill.name,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      decoration: _completedIds.contains(drill.id)
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                  ),
                  subtitle: Text(
                    '${drill.prescription}\n${drill.focus}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  isThreeLine: true,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ],
        ),
      ),
    );
  }
}
