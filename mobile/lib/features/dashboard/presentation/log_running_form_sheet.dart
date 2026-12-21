import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../activities/data/activities_repository.dart';
import '../../activities/domain/running_activity.dart';

/// Opens the optional Huawei Watch IMU 6-axis Running Form sheet (`M4`).
Future<bool?> showLogRunningFormSheet(
  BuildContext context, {
  required RunningActivity activity,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => LogRunningFormSheet(activity: activity),
  );
}

class LogRunningFormSheet extends ConsumerStatefulWidget {
  const LogRunningFormSheet({super.key, required this.activity});

  final RunningActivity activity;

  @override
  ConsumerState<LogRunningFormSheet> createState() =>
      _LogRunningFormSheetState();
}

class _LogRunningFormSheetState extends ConsumerState<LogRunningFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _gctController;
  late final TextEditingController _oscController;
  late final TextEditingController _balanceController;

  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _gctController = TextEditingController(
      text: widget.activity.gctMs?.toString() ?? '',
    );
    _oscController = TextEditingController(
      text: widget.activity.verticalOscCm?.toStringAsFixed(1) ?? '',
    );
    _balanceController = TextEditingController(
      text: widget.activity.balanceLeftPct?.toStringAsFixed(1) ?? '',
    );
  }

  @override
  void dispose() {
    _gctController.dispose();
    _oscController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  double? get _parsedLeftBalance {
    final raw = _balanceController.text.trim().replaceAll(',', '.');
    if (raw.isEmpty) {
      return null;
    }
    final v = double.tryParse(raw);
    if (v == null || v < 30 || v > 70) {
      return null;
    }
    return v;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final gctText = _gctController.text.trim();
    final oscText = _oscController.text.trim().replaceAll(',', '.');
    final balText = _balanceController.text.trim().replaceAll(',', '.');

    final gct = gctText.isEmpty ? null : int.tryParse(gctText);
    final osc = oscText.isEmpty ? null : double.tryParse(oscText);
    final bal = balText.isEmpty ? null : double.tryParse(balText);

    if (gct == null && osc == null && bal == null) {
      setState(() {
        _errorMessage = 'Enter at least one Huawei Running Form metric.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(activitiesRepositoryProvider)
          .saveRunningFormMetrics(
            activityId: widget.activity.id,
            gctMs: gct,
            verticalOscCm: osc,
            balanceLeftPct: bal,
          );
      ref.invalidate(activitiesListProvider);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorMessage = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final leftBal = _parsedLeftBalance;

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
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Log Huawei Running Form',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Copy optional IMU 6-axis metrics from Huawei Health for '
                  '"${widget.activity.title}" (not exposed via cloud API).',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _gctController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Ground Contact',
                          hintText: '282',
                          suffixText: 'ms',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final raw = (value ?? '').trim();
                          if (raw.isEmpty) return null;
                          final parsed = int.tryParse(raw);
                          if (parsed == null || parsed < 100 || parsed > 500) {
                            return '100–500 ms';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextFormField(
                        controller: _oscController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Vertical Osc.',
                          hintText: '7.1',
                          suffixText: 'cm',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final raw = (value ?? '').trim().replaceAll(',', '.');
                          if (raw.isEmpty) return null;
                          final parsed = double.tryParse(raw);
                          if (parsed == null || parsed < 2 || parsed > 25) {
                            return '2.0–25.0 cm';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _balanceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Left Foot Balance (%)',
                    hintText: '49.3',
                    suffixText: '%',
                    helperText: leftBal != null
                        ? 'Right foot auto-calculated: ${(100 - leftBal).toStringAsFixed(1)}%'
                        : 'Range 30.0–70.0% (ideal 49.0–51.0%)',
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final raw = (value ?? '').trim().replaceAll(',', '.');
                    if (raw.isEmpty) return null;
                    final parsed = double.tryParse(raw);
                    if (parsed == null || parsed < 30 || parsed > 70) {
                      return 'Must be between 30 and 70%.';
                    }
                    return null;
                  },
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.statusDanger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.statusDanger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save Running Form Metrics'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
