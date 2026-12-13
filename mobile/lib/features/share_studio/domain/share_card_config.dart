import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../activities/domain/running_activity.dart';

/// Visual layout templates available for free in Run Share Studio.
enum ShareTemplate {
  boldStory('bold_story', 'Bold Story'),
  classicCard('classic_card', 'Classic'),
  transparentSticker('transparent_sticker', 'PNG Sticker'),
  indoorSplits('indoor_splits', 'Indoor Splits');

  const ShareTemplate(this.id, this.label);

  final String id;
  final String label;

  bool get isTransparentAlpha => this == ShareTemplate.transparentSticker;

  static ShareTemplate fromId(String? id) {
    for (final template in values) {
      if (template.id == id) {
        return template;
      }
    }
    return ShareTemplate.boldStory;
  }
}

/// Output canvas aspect ratios for Instagram Stories, Feed, and Square posts.
enum ShareAspectRatio {
  story9x16('9:16', '9:16 Story', 9 / 16),
  portrait4x5('4:5', '4:5 Feed', 4 / 5),
  square1x1('1:1', '1:1 Square', 1.0);

  const ShareAspectRatio(this.id, this.label, this.ratio);

  final String id;
  final String label;
  final double ratio;

  static ShareAspectRatio fromId(String? id) {
    for (final item in values) {
      if (item.id == id) {
        return item;
      }
    }
    return ShareAspectRatio.story9x16;
  }
}

/// Toggleable telemetry pills and stats shown on the share card.
enum ShareMetricOption {
  pace('pace', 'Pace'),
  duration('duration', 'Time'),
  avgHr('avg_hr', 'Avg HR'),
  cadence('cadence', 'Cadence'),
  elevation('elevation', 'Elevation'),
  shoe('shoe', 'Shoe'),
  rpe('rpe', 'RPE'),
  location('location', 'Location');

  const ShareMetricOption(this.id, this.label);

  final String id;
  final String label;

  static ShareMetricOption? fromId(String id) {
    for (final item in values) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }
}

/// Typography aesthetic presets for headlines and telemetry readouts.
enum ShareTypographyStyle {
  athleticBold('athletic_bold', 'Athletic Bold'),
  cleanMinimal('clean_minimal', 'Clean'),
  editorialMono('editorial_mono', 'Telemetry');

  const ShareTypographyStyle(this.id, this.label);

  final String id;
  final String label;

  static ShareTypographyStyle fromId(String? id) {
    for (final item in values) {
      if (item.id == id) {
        return item;
      }
    }
    return ShareTypographyStyle.athleticBold;
  }
}

/// Vertical anchor for positioning stats over a user photo without blocking faces.
enum ShareOverlayAlignment {
  top('top', 'Top', MainAxisAlignment.start),
  center('center', 'Center', MainAxisAlignment.center),
  bottom('bottom', 'Bottom', MainAxisAlignment.end);

  const ShareOverlayAlignment(this.id, this.label, this.axisAlignment);

  final String id;
  final String label;
  final MainAxisAlignment axisAlignment;

  static ShareOverlayAlignment fromId(String? id) {
    for (final item in values) {
      if (item.id == id) {
        return item;
      }
    }
    return ShareOverlayAlignment.bottom;
  }
}

/// Curated dark-asphalt and kinetic gradient backdrops when no photo is picked.
enum ShareBackgroundPreset {
  asphaltDark('asphalt_dark', 'Asphalt', [
    Color(0xFF111317),
    Color(0xFF1F242E),
  ]),
  kineticSunset('kinetic_sunset', 'Sunset', [
    Color(0xFF1A1412),
    Color(0xFF69240D),
  ]),
  emeraldTrail('emerald_trail', 'Trail', [
    Color(0xFF0E1B15),
    Color(0xFF14452C),
  ]),
  midnightCobalt('midnight_cobalt', 'Cobalt', [
    Color(0xFF0F172A),
    Color(0xFF1E3A8A),
  ]);

  const ShareBackgroundPreset(this.id, this.label, this.gradientColors);

  final String id;
  final String label;
  final List<Color> gradientColors;

  static ShareBackgroundPreset fromId(String? id) {
    for (final item in values) {
      if (item.id == id) {
        return item;
      }
    }
    return ShareBackgroundPreset.asphaltDark;
  }
}

/// Accent swatch choices for the vector GPS route and highlight labels.
const kShareAccentPalette = <({String label, int argb})>[
  (label: 'Orange', argb: 0xFFFF6A3D),
  (label: 'White', argb: 0xFFFFFFFF),
  (label: 'Emerald', argb: 0xFF28D17C),
  (label: 'Cobalt', argb: 0xFF60A5FA),
  (label: 'Amber', argb: 0xFFF59E0B),
];

/// Complete serializable customization state for Run Share Studio.
class ShareCardConfig {
  const ShareCardConfig({
    this.template = ShareTemplate.boldStory,
    this.aspectRatio = ShareAspectRatio.story9x16,
    this.typography = ShareTypographyStyle.athleticBold,
    this.alignment = ShareOverlayAlignment.bottom,
    this.backgroundPreset = ShareBackgroundPreset.asphaltDark,
    this.accentColorValue = 0xFFFF6A3D,
    this.scrimOpacity = 0.48,
    this.showRoute = true,
    this.showWatermark = true,
    this.visibleMetrics = const {
      ShareMetricOption.pace,
      ShareMetricOption.duration,
      ShareMetricOption.avgHr,
      ShareMetricOption.location,
    },
  });

  final ShareTemplate template;
  final ShareAspectRatio aspectRatio;
  final ShareTypographyStyle typography;
  final ShareOverlayAlignment alignment;
  final ShareBackgroundPreset backgroundPreset;
  final int accentColorValue;
  final double scrimOpacity;
  final bool showRoute;
  final bool showWatermark;
  final Set<ShareMetricOption> visibleMetrics;

  Color get accentColor => Color(accentColorValue);

  ShareCardConfig copyWith({
    ShareTemplate? template,
    ShareAspectRatio? aspectRatio,
    ShareTypographyStyle? typography,
    ShareOverlayAlignment? alignment,
    ShareBackgroundPreset? backgroundPreset,
    int? accentColorValue,
    double? scrimOpacity,
    bool? showRoute,
    bool? showWatermark,
    Set<ShareMetricOption>? visibleMetrics,
  }) {
    return ShareCardConfig(
      template: template ?? this.template,
      aspectRatio: aspectRatio ?? this.aspectRatio,
      typography: typography ?? this.typography,
      alignment: alignment ?? this.alignment,
      backgroundPreset: backgroundPreset ?? this.backgroundPreset,
      accentColorValue: accentColorValue ?? this.accentColorValue,
      scrimOpacity: scrimOpacity ?? this.scrimOpacity,
      showRoute: showRoute ?? this.showRoute,
      showWatermark: showWatermark ?? this.showWatermark,
      visibleMetrics: visibleMetrics ?? this.visibleMetrics,
    );
  }

  ShareCardConfig toggleMetric(ShareMetricOption metric) {
    final next = Set<ShareMetricOption>.from(visibleMetrics);
    if (next.contains(metric)) {
      next.remove(metric);
    } else {
      next.add(metric);
    }
    return copyWith(visibleMetrics: next);
  }

  Map<String, dynamic> toJson() {
    return {
      'template': template.id,
      'aspect_ratio': aspectRatio.id,
      'typography': typography.id,
      'alignment': alignment.id,
      'background_preset': backgroundPreset.id,
      'accent_color': accentColorValue,
      'scrim_opacity': scrimOpacity,
      'show_route': showRoute,
      'show_watermark': showWatermark,
      'visible_metrics': visibleMetrics.map((m) => m.id).toList(),
    };
  }

  factory ShareCardConfig.fromJson(Map<String, dynamic> json) {
    final rawMetrics = json['visible_metrics'];
    final metrics = <ShareMetricOption>{};
    if (rawMetrics is List) {
      for (final item in rawMetrics) {
        final parsed = ShareMetricOption.fromId(item.toString());
        if (parsed != null) {
          metrics.add(parsed);
        }
      }
    }

    return ShareCardConfig(
      template: ShareTemplate.fromId(json['template'] as String?),
      aspectRatio: ShareAspectRatio.fromId(json['aspect_ratio'] as String?),
      typography: ShareTypographyStyle.fromId(json['typography'] as String?),
      alignment: ShareOverlayAlignment.fromId(json['alignment'] as String?),
      backgroundPreset: ShareBackgroundPreset.fromId(
        json['background_preset'] as String?,
      ),
      accentColorValue:
          (json['accent_color'] as num?)?.toInt() ??
          AppColors.brandPrimaryDark.toARGB32(),
      scrimOpacity: ((json['scrim_opacity'] as num?)?.toDouble() ?? 0.48).clamp(
        0.0,
        0.85,
      ),
      showRoute: (json['show_route'] as bool?) ?? true,
      showWatermark: (json['show_watermark'] as bool?) ?? true,
      visibleMetrics: metrics.isEmpty
          ? const {
              ShareMetricOption.pace,
              ShareMetricOption.duration,
              ShareMetricOption.avgHr,
            }
          : metrics,
    );
  }
}

/// Saved user template row from `public.share_presets`.
class SavedSharePreset {
  const SavedSharePreset({
    required this.id,
    required this.presetName,
    required this.config,
    required this.isDefault,
  });

  final String id;
  final String presetName;
  final ShareCardConfig config;
  final bool isDefault;

  factory SavedSharePreset.fromMap(Map<String, dynamic> map) {
    final rawConfig = map['layout_config_json'];
    final configMap = rawConfig is Map
        ? Map<String, dynamic>.from(rawConfig)
        : const <String, dynamic>{};
    return SavedSharePreset(
      id: map['id'] as String,
      presetName: (map['preset_name'] as String?) ?? 'Custom Preset',
      config: ShareCardConfig.fromJson(configMap),
      isDefault: (map['is_default'] as bool?) ?? false,
    );
  }
}

/// Sample activity used for interactive preview before the first watch sync.
abstract final class ShareStudioSample {
  static const samplePolyline = r'_p~iF~ps|U_ulLnnqC_mqNvxq`@';

  static RunningActivity demoRun() {
    return RunningActivity(
      id: 'demo-preview-run',
      title: 'Morning Long Run · Monas–GBK',
      startedAt: DateTime(2026, 12, 10, 6, 15),
      distanceKm: 10.53,
      durationSec: 5294,
      avgPaceSecKm: 503,
      avgHr: 152,
      avgCadence: 168,
      elevationGainM: 42,
      cardiacDriftPct: 4.1,
      routePolyline: samplePolyline,
      splits: const [
        ActivitySplit(km: 1, paceSecKm: 512, avgHr: 138, tag: 'steady'),
        ActivitySplit(km: 2, paceSecKm: 505, avgHr: 144, tag: 'steady'),
        ActivitySplit(km: 3, paceSecKm: 498, avgHr: 149, tag: 'steady'),
        ActivitySplit(km: 4, paceSecKm: 490, avgHr: 155, tag: 'surge'),
        ActivitySplit(km: 5, paceSecKm: 515, avgHr: 150, tag: 'steady'),
      ],
      rpe: 7,
      activityType: ActivityType.run,
      isIndoor: false,
      locationLabel: 'Monas – GBK, Jakarta',
      feelTags: const ['Hot & Humid'],
    );
  }
}
