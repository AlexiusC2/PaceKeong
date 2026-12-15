import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_tokens.dart';
import '../../../../core/widgets/pacekeong_logo_mark.dart';
import '../../../activities/domain/polyline_decoder.dart';
import '../../../activities/domain/running_activity.dart';
import '../../../activities/presentation/widgets/route_polyline_canvas.dart';
import '../../../activities/presentation/widgets/splits_bar_chart.dart';
import '../../domain/share_card_config.dart';

/// Live preview & exportable RepaintBoundary canvas for Run Share Studio.
///
/// In [ShareTemplate.transparentSticker] mode, the alpha checkerboard is drawn
/// *outside* [boundaryKey] so the exported PNG retains genuine transparent
/// background pixels.
class RunShareCanvas extends StatelessWidget {
  const RunShareCanvas({
    super.key,
    required this.boundaryKey,
    required this.activity,
    required this.config,
    this.shoeName,
    this.photoBytes,
  });

  final GlobalKey boundaryKey;
  final RunningActivity activity;
  final ShareCardConfig config;
  final String? shoeName;
  final Uint8List? photoBytes;

  @override
  Widget build(BuildContext context) {
    final isAlpha = config.template.isTransparentAlpha;
    const canonicalWidth = 360.0;
    final canonicalHeight = canonicalWidth / config.aspectRatio.ratio;

    return FittedBox(
      fit: BoxFit.contain,
      child: SizedBox(
        width: canonicalWidth,
        height: canonicalHeight,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (isAlpha)
                const CustomPaint(
                  painter: _AlphaCheckerboardPainter(),
                  size: Size.infinite,
                ),
              RepaintBoundary(
                key: boundaryKey,
                child: _CanvasContent(
                  activity: activity,
                  config: config,
                  shoeName: shoeName,
                  photoBytes: photoBytes,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CanvasContent extends StatelessWidget {
  const _CanvasContent({
    required this.activity,
    required this.config,
    this.shoeName,
    this.photoBytes,
  });

  final RunningActivity activity;
  final ShareCardConfig config;
  final String? shoeName;
  final Uint8List? photoBytes;

  List<({String label, String value})> _buildPrimaryMetrics() {
    final items = <({String label, String value})>[];
    if (config.visibleMetrics.contains(ShareMetricOption.pace)) {
      items.add((label: 'PACE', value: activity.formattedPace));
    }
    if (config.visibleMetrics.contains(ShareMetricOption.duration)) {
      items.add((label: 'TIME', value: activity.formattedDuration));
    }
    if (config.visibleMetrics.contains(ShareMetricOption.avgHr) &&
        activity.avgHr != null) {
      items.add((label: 'AVG HR', value: '${activity.avgHr} bpm'));
    }
    if (config.visibleMetrics.contains(ShareMetricOption.cadence) &&
        activity.avgCadence != null) {
      items.add((label: 'CADENCE', value: '${activity.avgCadence} spm'));
    }
    if (config.visibleMetrics.contains(ShareMetricOption.elevation) &&
        activity.elevationGainM != null) {
      items.add((
        label: 'ELEV',
        value: '+${activity.elevationGainM!.round()} m',
      ));
    }
    return items;
  }

  TextStyle _heroStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.displaySmall ?? const TextStyle();
    return switch (config.typography) {
      ShareTypographyStyle.athleticBold => base.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w900,
        letterSpacing: -1.2,
        height: 1.0,
        shadows: _textShadows,
      ),
      ShareTypographyStyle.cleanMinimal => base.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        height: 1.05,
        shadows: _textShadows,
      ),
      ShareTypographyStyle.editorialMono => base.copyWith(
        color: Colors.white,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
        height: 1.05,
        fontFeatures: const [FontFeature.tabularFigures()],
        shadows: _textShadows,
      ),
    };
  }

  static const _textShadows = <Shadow>[
    Shadow(color: Color(0x88000000), blurRadius: 8, offset: Offset(0, 2)),
  ];

  @override
  Widget build(BuildContext context) {
    final isAlpha = config.template.isTransparentAlpha;
    final hasValidRoute = decodePolyline(activity.routePolyline).length >= 2;
    final showRouteVisual =
        config.showRoute &&
        hasValidRoute &&
        config.template != ShareTemplate.indoorSplits;
    final showSplitsVisual =
        config.template == ShareTemplate.indoorSplits ||
        (!hasValidRoute && activity.splits.isNotEmpty);

    return Container(
      decoration: isAlpha
          ? const BoxDecoration(color: Colors.transparent)
          : BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: config.backgroundPreset.gradientColors,
              ),
            ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!isAlpha && photoBytes != null) ...[
            Image.memory(photoBytes!, fit: BoxFit.cover, gaplessPlayback: true),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: config.scrimOpacity * 0.55),
                    Colors.black.withValues(alpha: config.scrimOpacity * 0.35),
                    Colors.black.withValues(alpha: config.scrimOpacity),
                  ],
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.all(20),
            child: _buildTemplateBody(
              context: context,
              showRouteVisual: showRouteVisual,
              showSplitsVisual: showSplitsVisual,
              metrics: _buildPrimaryMetrics(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateBody({
    required BuildContext context,
    required bool showRouteVisual,
    required bool showSplitsVisual,
    required List<({String label, String value})> metrics,
  }) {
    final theme = Theme.of(context);
    final showLocation =
        config.visibleMetrics.contains(ShareMetricOption.location) &&
        activity.locationLabel != null &&
        activity.locationLabel!.isNotEmpty;
    final showShoe =
        config.visibleMetrics.contains(ShareMetricOption.shoe) &&
        shoeName != null &&
        shoeName!.isNotEmpty;
    final showRpe =
        config.visibleMetrics.contains(ShareMetricOption.rpe) &&
        activity.rpe != null;

    if (config.template == ShareTemplate.classicCard) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeaderRow(
            title: activity.title,
            subtitle: showLocation
                ? activity.locationLabel!
                : activity.formattedDate,
            accentColor: config.accentColor,
            showWatermark: config.showWatermark,
          ),
          const Spacer(),
          if (showRouteVisual)
            SizedBox(
              height: 150,
              width: double.infinity,
              child: RoutePolylineCanvas(
                encodedPolyline: activity.routePolyline,
                strokeColor: config.accentColor,
                strokeWidth: 4,
              ),
            )
          else if (showSplitsVisual)
            SplitsBarChart(
              splits: activity.splits.take(8).toList(growable: false),
              onDarkSurface: true,
              maxBarHeight: 64,
            ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                activity.distanceKm.toStringAsFixed(2),
                style: _heroStyle(context),
              ),
              const SizedBox(width: 6),
              Text(
                'km',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: config.accentColor,
                  fontWeight: FontWeight.w800,
                  shadows: _textShadows,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _MetricsWrap(metrics: metrics),
          if (showShoe || showRpe) ...[
            const SizedBox(height: 10),
            _ContextPillsRow(
              shoeName: showShoe ? shoeName : null,
              rpe: showRpe ? activity.rpe : null,
              accentColor: config.accentColor,
            ),
          ],
        ],
      );
    }

    // Bold Story, Transparent PNG Sticker, and Indoor Splits layouts
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (config.showWatermark)
          Row(
            children: [
              Expanded(
                child: Text(
                  config.template == ShareTemplate.indoorSplits
                      ? 'INDOOR · TREADMILL'
                      : activity.activityType.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: config.accentColor,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    shadows: _textShadows,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              const _WatermarkPill(),
            ],
          ),
        Expanded(
          child: Column(
            mainAxisAlignment: config.alignment.axisAlignment,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showRouteVisual) ...[
                SizedBox(
                  height: config.aspectRatio == ShareAspectRatio.square1x1
                      ? 96
                      : 132,
                  width: double.infinity,
                  child: RoutePolylineCanvas(
                    encodedPolyline: activity.routePolyline,
                    strokeColor: config.accentColor,
                    strokeWidth: 4,
                    showEndpoints:
                        config.template != ShareTemplate.transparentSticker,
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (showSplitsVisual) ...[
                Text(
                  'KM SPLITS & HR PROFILE',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white70,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    shadows: _textShadows,
                  ),
                ),
                const SizedBox(height: 6),
                SplitsBarChart(
                  splits: activity.splits.take(7).toList(growable: false),
                  onDarkSurface: true,
                  maxBarHeight: 62,
                ),
                const SizedBox(height: 12),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    activity.distanceKm.toStringAsFixed(2),
                    style: _heroStyle(context),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'km',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: config.accentColor,
                      fontWeight: FontWeight.w800,
                      shadows: _textShadows,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                activity.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  shadows: _textShadows,
                ),
              ),
              if (showLocation) ...[
                const SizedBox(height: 2),
                Text(
                  activity.locationLabel!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white70,
                    shadows: _textShadows,
                  ),
                ),
              ],
              if (metrics.isNotEmpty) ...[
                const SizedBox(height: 12),
                _MetricsWrap(metrics: metrics),
              ],
              if (showShoe || showRpe) ...[
                const SizedBox(height: 10),
                _ContextPillsRow(
                  shoeName: showShoe ? shoeName : null,
                  rpe: showRpe ? activity.rpe : null,
                  accentColor: config.accentColor,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.showWatermark,
  });

  final String title;
  final String subtitle;
  final Color accentColor;
  final bool showWatermark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: accentColor.withValues(alpha: 0.9),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        if (showWatermark) const _WatermarkPill(),
      ],
    );
  }
}

class _WatermarkPill extends StatelessWidget {
  const _WatermarkPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const PaceKeongLogoMark(size: 16, radius: 4),
          const SizedBox(width: 5),
          Text(
            'PACEKEONG',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricsWrap extends StatelessWidget {
  const _MetricsWrap({required this.metrics});

  final List<({String label, String value})> metrics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: 18,
      runSpacing: 10,
      children: [
        for (final item in metrics)
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white70,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                item.value,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  shadows: const [
                    Shadow(color: Color(0x88000000), blurRadius: 6),
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _ContextPillsRow extends StatelessWidget {
  const _ContextPillsRow({this.shoeName, this.rpe, required this.accentColor});

  final String? shoeName;
  final int? rpe;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        if (shoeName != null)
          _OverlayChip(label: 'Shoe · $shoeName', borderColor: accentColor),
        if (rpe != null)
          _OverlayChip(label: 'RPE $rpe/10', borderColor: Colors.white38),
      ],
    );
  }
}

class _OverlayChip extends StatelessWidget {
  const _OverlayChip({required this.label, required this.borderColor});

  final String label;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor.withValues(alpha: 0.7)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _AlphaCheckerboardPainter extends CustomPainter {
  const _AlphaCheckerboardPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const tile = 14.0;
    final light = Paint()..color = const Color(0xFF2B303A);
    final dark = Paint()..color = const Color(0xFF1E222B);

    for (var y = 0.0; y < size.height; y += tile) {
      for (var x = 0.0; x < size.width; x += tile) {
        final isEven = ((x ~/ tile) + (y ~/ tile)).isEven;
        canvas.drawRect(Rect.fromLTWH(x, y, tile, tile), isEven ? light : dark);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
