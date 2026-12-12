import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/running_activity.dart';

/// Visual vertical bar chart for per-kilometer pace & HR splits.
///
/// Faster kilometers render taller bars so surges and walk breaks are
/// immediately scannable. Supports both light cards (`C1`) and dark asphalt
/// indoor fallback cards (`E4`).
class SplitsBarChart extends StatelessWidget {
  const SplitsBarChart({
    super.key,
    required this.splits,
    this.onDarkSurface = false,
    this.maxBarHeight = 96,
  });

  final List<ActivitySplit> splits;
  final bool onDarkSurface;
  final double maxBarHeight;

  Color _barColor(ActivitySplit split) {
    final normalized = split.displayTag?.toLowerCase();
    return switch (normalized) {
      'surge' =>
        onDarkSurface ? AppColors.brandPrimaryDark : AppColors.statusDanger,
      'walk' => AppColors.statusWarning,
      'drop' => AppColors.statusInfo,
      _ => onDarkSurface ? const Color(0xFF28D17C) : AppColors.statusSuccess,
    };
  }

  @override
  Widget build(BuildContext context) {
    final validSplits = splits
        .where((s) => s.paceSecKm > 0)
        .toList(growable: false);
    if (validSplits.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final labelColor = onDarkSurface
        ? AppColors.darkTextSecondary
        : theme.colorScheme.onSurfaceVariant;
    final valueColor = onDarkSurface
        ? AppColors.darkTextPrimary
        : theme.colorScheme.onSurface;

    var minPace = validSplits.first.paceSecKm;
    var maxPace = validSplits.first.paceSecKm;
    for (final split in validSplits) {
      if (split.paceSecKm < minPace) minPace = split.paceSecKm;
      if (split.paceSecKm > maxPace) maxPace = split.paceSecKm;
    }
    final paceSpan = math.max(1, maxPace - minPace);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < validSplits.length; i++) ...[
            _SplitBarItem(
              split: validSplits[i],
              barHeight: _computeHeight(
                pace: validSplits[i].paceSecKm,
                minPace: minPace,
                maxPace: maxPace,
                paceSpan: paceSpan,
              ),
              maxBarHeight: maxBarHeight,
              barColor: _barColor(validSplits[i]),
              labelColor: labelColor,
              valueColor: valueColor,
            ),
            if (i < validSplits.length - 1)
              const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
  }

  double _computeHeight({
    required int pace,
    required int minPace,
    required int maxPace,
    required int paceSpan,
  }) {
    if (minPace == maxPace) {
      return maxBarHeight * 0.72;
    }
    // Invert pace so faster km (lower sec/km) draws a taller bar.
    final speedRatio = (maxPace - pace) / paceSpan;
    return maxBarHeight * (0.36 + speedRatio * 0.64);
  }
}

class _SplitBarItem extends StatelessWidget {
  const _SplitBarItem({
    required this.split,
    required this.barHeight,
    required this.maxBarHeight,
    required this.barColor,
    required this.labelColor,
    required this.valueColor,
  });

  final ActivitySplit split;
  final double barHeight;
  final double maxBarHeight;
  final Color barColor;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shortPace = split.formattedPace.replaceAll('/km', '');

    return SizedBox(
      width: 44,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            shortPace,
            maxLines: 1,
            style: theme.textTheme.labelSmall?.copyWith(
              color: valueColor,
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: maxBarHeight,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: 28,
                height: barHeight,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'K${split.km}',
            style: theme.textTheme.labelSmall?.copyWith(
              color: labelColor,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (split.avgHr != null)
            Text(
              '${split.avgHr}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: labelColor,
                fontSize: 10,
              ),
            ),
        ],
      ),
    );
  }
}
