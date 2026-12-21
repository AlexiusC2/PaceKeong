import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_tokens.dart';
import '../../../activities/domain/running_activity.dart';
import '../../data/share_studio_service.dart';
import '../../domain/share_card_config.dart';

/// Opens the Share Studio Export & Save Preset bottom sheet (`M6`).
Future<void> showShareExportSheet(
  BuildContext context, {
  required GlobalKey boundaryKey,
  required RunningActivity activity,
  required ShareCardConfig config,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ShareExportSheet(
      boundaryKey: boundaryKey,
      activity: activity,
      config: config,
    ),
  );
}

class ShareExportSheet extends ConsumerStatefulWidget {
  const ShareExportSheet({
    super.key,
    required this.boundaryKey,
    required this.activity,
    required this.config,
  });

  final GlobalKey boundaryKey;
  final RunningActivity activity;
  final ShareCardConfig config;

  @override
  ConsumerState<ShareExportSheet> createState() => _ShareExportSheetState();
}

class _ShareExportSheetState extends ConsumerState<ShareExportSheet> {
  final _presetNameController = TextEditingController();
  double _pixelRatio = 3.0;
  bool _isExporting = false;
  bool _isSavingPreset = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _presetNameController.dispose();
    super.dispose();
  }

  Future<void> _exportAndShare() async {
    setState(() {
      _isExporting = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final service = ref.read(shareStudioExportServiceProvider);
      final pngBytes = await service.capturePngBytes(
        widget.boundaryKey,
        pixelRatio: _pixelRatio,
      );
      final suffix = widget.config.template.isTransparentAlpha
          ? 'sticker_alpha'
          : widget.config.template.id;
      final fileName =
          'pacekeong_${widget.activity.distanceKm.toStringAsFixed(1)}km_$suffix.png';
      final caption =
          '${widget.activity.title} · ${widget.activity.distanceKm.toStringAsFixed(2)} km '
          '(${widget.activity.formattedPace}) — tracked with PaceKeong';

      await service.sharePngBytes(
        pngBytes,
        fileName: fileName,
        caption: caption,
      );
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isError = true;
          _statusMessage = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _savePreset() async {
    setState(() {
      _isSavingPreset = true;
      _statusMessage = null;
      _isError = false;
    });

    try {
      final saved = await ref
          .read(sharePresetsRepositoryProvider)
          .savePreset(
            presetName: _presetNameController.text,
            config: widget.config,
          );
      ref.invalidate(sharePresetsProvider);
      if (mounted) {
        _presetNameController.clear();
        setState(() {
          _isError = false;
          _statusMessage = 'Saved preset "${saved.presetName}".';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _isError = true;
          _statusMessage = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSavingPreset = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final isAlpha = widget.config.template.isTransparentAlpha;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          bottomInset + AppSpacing.md,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Export & Share Run Card',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                isAlpha
                    ? 'Rendered 100% locally as a Transparent Alpha PNG sticker — '
                          'drop straight onto Instagram Stories, Reels, or WhatsApp.'
                    : 'Rendered 100% locally in HD (${widget.config.aspectRatio.label}) '
                          'with zero subscription paywall.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Export Resolution',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ChoiceChip(
                    label: const Text('HD (2x)'),
                    selected: _pixelRatio == 2.0,
                    onSelected: (_) => setState(() => _pixelRatio = 2.0),
                  ),
                  ChoiceChip(
                    label: const Text('Ultra HD (3x)'),
                    selected: _pixelRatio == 3.0,
                    onSelected: (_) => setState(() => _pixelRatio = 3.0),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              FilledButton.icon(
                onPressed: _isExporting ? null : _exportAndShare,
                icon: _isExporting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.ios_share_rounded),
                label: Text(
                  isAlpha
                      ? 'Share Transparent Alpha PNG'
                      : 'Share HD PNG to IG / WhatsApp',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const Divider(),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Save Layout as Reusable Preset',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _presetNameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        hintText: 'e.g. Sunday Long Run Story',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  OutlinedButton(
                    onPressed: _isSavingPreset ? null : _savePreset,
                    child: _isSavingPreset
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Save'),
                  ),
                ],
              ),
              if (_statusMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color:
                        (_isError
                                ? AppColors.statusDanger
                                : AppColors.statusSuccess)
                            .withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: _isError
                          ? AppColors.statusDanger
                          : AppColors.statusSuccess,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
