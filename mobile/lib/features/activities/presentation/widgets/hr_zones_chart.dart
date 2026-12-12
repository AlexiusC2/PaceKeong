import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../domain/running_activity.dart';

/// Normalized single heart-rate zone entry for distribution charts.
class HrZoneSlice {
  const HrZoneSlice({
    required this.zoneNumber,
    required this.label,
    required this.color,
    required this.seconds,
    required this.fraction,
  });

  final int zoneNumber;
  final String label;
  final Color color;
  final int? seconds;
  final double fraction;

  int get percent => (fraction * 100).round();
}

const _zoneMeta = <({String label, Color color})>[
  (label: 'Recovery', color: AppColors.statusInfo),
  (label: 'Aerobic', color: AppColors.statusSuccess),
  (label: 'Tempo', color: AppColors.statusWarning),
  (label: 'Threshold', color: AppColors.brandPrimary),
  (label: 'Max', color: AppColors.statusDanger),
];

/// Parses `public.activities.hr_zones_json` (`z1_sec..z5_sec` or `z1..z5`).
List<HrZoneSlice> parseHrZoneSlices(Map<String, double> rawZones) {
  if (rawZones.isEmpty) {
    return const [];
  }

  final lowerMap = <String, double>{
    for (final entry in rawZones.entries)
      entry.key.toLowerCase(): entry.value < 0 ? 0 : entry.value,
  };

  final values = <double>[];
  var hasSecKeys = false;
  for (var i = 1; i <= 5; i++) {
    final secKey = 'z${i}_sec';
    final plainKey = 'z$i';
    if (lowerMap.containsKey(secKey)) {
      hasSecKeys = true;
      values.add(lowerMap[secKey] ?? 0);
    } else {
      values.add(lowerMap[plainKey] ?? 0);
    }
  }

  final total = values.fold<double>(0, (sum, v) => sum + v);
  if (total <= 0) {
    return const [];
  }

  return List<HrZoneSlice>.generate(5, (index) {
    final raw = values[index];
    final meta = _zoneMeta[index];
    return HrZoneSlice(
      zoneNumber: index + 1,
      label: meta.label,
      color: meta.color,
      seconds: hasSecKeys ? raw.round() : null,
      fraction: (raw / total).clamp(0.0, 1.0),
    );
  }, growable: false);
}

/// Stacked Z1–Z5 heart-rate distribution bar with semantic zone breakdown.
class HrZonesChart extends StatelessWidget {
  const HrZonesChart({super.key, required this.hrZones});

  final Map<String, double> hrZones;

  @override
  Widget build(BuildContext context) {
    final slices = parseHrZoneSlices(hrZones);
    if (slices.isEmpty) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final nonZero = slices.where((s) => s.fraction > 0).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 12,
            child: Row(
              children: [
                for (var i = 0; i < nonZero.length; i++) ...[
                  Expanded(
                    flex: (nonZero[i].fraction * 1000).round().clamp(1, 1000),
                    child: Container(color: nonZero[i].color),
                  ),
                  if (i < nonZero.length - 1) const SizedBox(width: 2),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final slice in slices)
          if (slice.fraction > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: slice.color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    width: 32,
                    child: Text(
                      'Z${slice.zoneNumber}',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      slice.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (slice.seconds != null) ...[
                    Text(
                      formatDuration(slice.seconds!),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                  ],
                  SizedBox(
                    width: 40,
                    child: Text(
                      '${slice.percent}%',
                      textAlign: TextAlign.end,
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}
