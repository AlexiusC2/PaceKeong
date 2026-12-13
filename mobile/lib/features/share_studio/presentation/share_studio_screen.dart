import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../activities/data/activities_repository.dart';
import '../../activities/domain/polyline_decoder.dart';
import '../../activities/domain/running_activity.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../shoes/domain/shoe.dart';
import '../data/share_studio_service.dart';
import '../domain/share_card_config.dart';
import 'widgets/run_share_canvas.dart';
import 'widgets/share_export_sheet.dart';

enum _EditorTab {
  template('Template'),
  stats('Stats'),
  style('Style'),
  backdrop('Backdrop');

  const _EditorTab(this.label);

  final String label;
}

/// Customizable photo, GPS route, and free Transparent PNG Sticker editor (`C3` & `C4`).
class ShareStudioScreen extends ConsumerStatefulWidget {
  const ShareStudioScreen({super.key, this.initialActivityId});

  final String? initialActivityId;

  @override
  ConsumerState<ShareStudioScreen> createState() => _ShareStudioScreenState();
}

class _ShareStudioScreenState extends ConsumerState<ShareStudioScreen> {
  final _boundaryKey = GlobalKey();
  final _picker = ImagePicker();

  ShareCardConfig _config = const ShareCardConfig();
  _EditorTab _activeTab = _EditorTab.template;
  String? _selectedActivityId;
  String? _initializedTemplateForActivityId;
  Uint8List? _photoBytes;

  @override
  void initState() {
    super.initState();
    _selectedActivityId = widget.initialActivityId;
  }

  RunningActivity _resolveActivity(List<RunningActivity> synced) {
    final running = synced
        .where((a) => a.activityType.isRunning)
        .toList(growable: false);
    if (running.isEmpty) {
      return ShareStudioSample.demoRun();
    }
    if (_selectedActivityId != null) {
      for (final item in running) {
        if (item.id == _selectedActivityId) {
          return item;
        }
      }
    }
    return running.first;
  }

  void _maybeAutoSelectIndoorTemplate(
    RunningActivity activity, {
    required bool isLoading,
  }) {
    if (isLoading || _initializedTemplateForActivityId == activity.id) {
      return;
    }
    _initializedTemplateForActivityId = activity.id;
    final hasValidRoute = decodePolyline(activity.routePolyline).length >= 2;
    if (activity.isIndoor || !hasValidRoute) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _config = _config.copyWith(template: ShareTemplate.indoorSplits);
          });
        }
      });
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 2160,
        imageQuality: 92,
      );
      if (picked == null) {
        return;
      }
      final bytes = await picked.readAsBytes();
      if (mounted) {
        setState(() {
          _photoBytes = bytes;
          if (_config.template.isTransparentAlpha) {
            _config = _config.copyWith(template: ShareTemplate.boldStory);
          }
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not pick photo: $error')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activitiesAsync = ref.watch(activitiesListProvider);
    final activities =
        activitiesAsync.asData?.value ?? const <RunningActivity>[];
    final runningActivities = activities
        .where((a) => a.activityType.isRunning)
        .toList(growable: false);
    final shoes = ref.watch(shoesListProvider).asData?.value ?? const <Shoe>[];
    final presets =
        ref.watch(sharePresetsProvider).asData?.value ??
        const <SavedSharePreset>[];

    final activity = _resolveActivity(activities);
    _maybeAutoSelectIndoorTemplate(
      activity,
      isLoading: activitiesAsync.isLoading,
    );

    String? shoeName;
    if (activity.shoeId != null) {
      for (final s in shoes) {
        if (s.id == activity.shoeId) {
          shoeName = s.fullName;
          break;
        }
      }
    }

    final isAlpha = _config.template.isTransparentAlpha;
    final isDemo = runningActivities.isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Run Share Studio'),
        actions: [
          Container(
            margin: const EdgeInsets.symmetric(vertical: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color:
                  (isAlpha ? AppColors.statusInfo : theme.colorScheme.primary)
                      .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              isAlpha ? 'ALPHA PNG' : 'FREE · HD',
              style: theme.textTheme.labelSmall?.copyWith(
                color: isAlpha
                    ? AppColors.statusInfo
                    : theme.colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Pick running photo from gallery',
            onPressed: () => _pickPhoto(ImageSource.gallery),
            icon: const Icon(Icons.add_photo_alternate_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (runningActivities.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: DropdownButtonFormField<String>(
                initialValue: activity.id,
                isDense: true,
                decoration: const InputDecoration(
                  labelText: 'Selected Run',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final item in runningActivities)
                    DropdownMenuItem(
                      value: item.id,
                      child: Text(
                        '${item.title} (${item.distanceKm.toStringAsFixed(2)} km)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _selectedActivityId = value;
                    _initializedTemplateForActivityId = null;
                  });
                },
              ),
            )
          else if (isDemo)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.auto_awesome_outlined,
                      size: 16,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Previewing sample run · Sync Huawei Watch to share your own runs',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: RunShareCanvas(
                  boundaryKey: _boundaryKey,
                  activity: activity,
                  config: _config,
                  shoeName: shoeName,
                  photoBytes: _photoBytes,
                ),
              ),
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final tab in _EditorTab.values) ...[
                            ChoiceChip(
                              label: Text(tab.label),
                              selected: _activeTab == tab,
                              onSelected: (_) =>
                                  setState(() => _activeTab = tab),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SizedBox(
                      height: 112,
                      child: SingleChildScrollView(
                        child: _buildActiveControls(context, presets),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton.icon(
                      onPressed: () => showShareExportSheet(
                        context,
                        boundaryKey: _boundaryKey,
                        activity: activity,
                        config: _config,
                      ),
                      icon: const Icon(Icons.ios_share_rounded),
                      label: Text(
                        isAlpha
                            ? 'Export Transparent PNG Sticker'
                            : 'Export & Share HD Card',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveControls(
    BuildContext context,
    List<SavedSharePreset> presets,
  ) {
    return switch (_activeTab) {
      _EditorTab.template => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final template in ShareTemplate.values)
                ChoiceChip(
                  label: Text(template.label),
                  selected: _config.template == template,
                  onSelected: (_) => setState(
                    () => _config = _config.copyWith(template: template),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final ratio in ShareAspectRatio.values)
                ChoiceChip(
                  label: Text(ratio.label),
                  selected: _config.aspectRatio == ratio,
                  onSelected: (_) => setState(
                    () => _config = _config.copyWith(aspectRatio: ratio),
                  ),
                ),
              for (final preset in presets)
                ActionChip(
                  avatar: const Icon(Icons.bookmark_outline, size: 16),
                  label: Text(preset.presetName),
                  onPressed: () => setState(() => _config = preset.config),
                ),
            ],
          ),
        ],
      ),
      _EditorTab.stats => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              FilterChip(
                label: const Text('GPS Route'),
                selected: _config.showRoute,
                onSelected: (v) =>
                    setState(() => _config = _config.copyWith(showRoute: v)),
              ),
              for (final metric in ShareMetricOption.values)
                FilterChip(
                  label: Text(metric.label),
                  selected: _config.visibleMetrics.contains(metric),
                  onSelected: (_) =>
                      setState(() => _config = _config.toggleMetric(metric)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            children: [
              for (final align in ShareOverlayAlignment.values)
                ChoiceChip(
                  label: Text('Pos: ${align.label}'),
                  selected: _config.alignment == align,
                  onSelected: (_) => setState(
                    () => _config = _config.copyWith(alignment: align),
                  ),
                ),
            ],
          ),
        ],
      ),
      _EditorTab.style => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final swatch in kShareAccentPalette)
                InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(
                    () => _config = _config.copyWith(
                      accentColorValue: swatch.argb,
                    ),
                  ),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: Color(swatch.argb),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _config.accentColorValue == swatch.argb
                            ? Theme.of(context).colorScheme.onSurface
                            : Colors.black26,
                        width: _config.accentColorValue == swatch.argb
                            ? 2.5
                            : 1,
                      ),
                    ),
                  ),
                ),
              FilterChip(
                label: const Text('Logo Watermark'),
                selected: _config.showWatermark,
                onSelected: (v) => setState(
                  () => _config = _config.copyWith(showWatermark: v),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final typo in ShareTypographyStyle.values)
                ChoiceChip(
                  label: Text(typo.label),
                  selected: _config.typography == typo,
                  onSelected: (_) => setState(
                    () => _config = _config.copyWith(typography: typo),
                  ),
                ),
            ],
          ),
        ],
      ),
      _EditorTab.backdrop => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pickPhoto(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('Gallery Photo'),
              ),
              if (_photoBytes != null)
                TextButton.icon(
                  onPressed: () => setState(() => _photoBytes = null),
                  icon: const Icon(Icons.close, size: 18),
                  label: const Text('Clear Photo'),
                ),
              for (final bg in ShareBackgroundPreset.values)
                ChoiceChip(
                  label: Text(bg.label),
                  selected:
                      _photoBytes == null && _config.backgroundPreset == bg,
                  onSelected: (_) => setState(() {
                    _photoBytes = null;
                    _config = _config.copyWith(backgroundPreset: bg);
                  }),
                ),
            ],
          ),
          if (_photoBytes != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(
              children: [
                Text(
                  'Photo Dim',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                Expanded(
                  child: Slider(
                    value: _config.scrimOpacity,
                    min: 0.0,
                    max: 0.8,
                    onChanged: (v) => setState(
                      () => _config = _config.copyWith(scrimOpacity: v),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    };
  }
}
