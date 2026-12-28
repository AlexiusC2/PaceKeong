import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../activities/data/activities_repository.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../sync/data/intervals_sync_repository.dart';

/// Race goal, HR zone calibration, and Intervals.icu watch connection wizard (Figma A2).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _raceNameController = TextEditingController(
    text: 'Jakarta International Marathon 2027',
  );
  final _restingHrController = TextEditingController(text: '54');
  final _maxHrController = TextEditingController(text: '188');
  final _athleteIdController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _watchModelController = TextEditingController(
    text: 'Huawei Watch Fit 5',
  );

  double _selectedDistanceKm = 21.1;
  DateTime _raceDate = DateTime(2027, 6, 13);
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _raceNameController.dispose();
    _restingHrController.dispose();
    _maxHrController.dispose();
    _athleteIdController.dispose();
    _apiKeyController.dispose();
    _watchModelController.dispose();
    super.dispose();
  }

  Future<void> _pickRaceDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _raceDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked != null) {
      setState(() => _raceDate = picked);
    }
  }

  Future<void> _completeSetup() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(intervalsSyncRepositoryProvider);
      final restingHr = int.parse(_restingHrController.text.trim());
      final maxHr = int.parse(_maxHrController.text.trim());

      await repo.saveRaceGoalAndHr(
        raceName: _raceNameController.text,
        raceDate: _raceDate,
        distanceKm: _selectedDistanceKm,
        targetTimeSec: _selectedDistanceKm >= 42
            ? 21600
            : _selectedDistanceKm >= 21
            ? 10500
            : 4500,
        restingHr: restingHr,
        maxHr: maxHr,
      );

      final athleteId = _athleteIdController.text.trim();
      final apiKey = _apiKeyController.text.trim();
      if (athleteId.isNotEmpty && apiKey.isNotEmpty) {
        await repo.connect(
          athleteId: athleteId,
          apiKey: apiKey,
          watchModel: _watchModelController.text,
        );
        await repo.syncNow(days: 30);
        ref.invalidate(intervalsConnectionProvider);
        ref.invalidate(activitiesListProvider);
        ref.invalidate(wellnessLogsProvider);
        ref.invalidate(shoesListProvider);
      }
      ref.invalidate(activeRaceGoalProvider);

      if (!mounted) return;
      context.go(AppRoutes.dashboard);
    } on SyncException catch (err) {
      if (!mounted) return;
      setState(() => _errorMessage = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            'Could not save setup. Check your connection and retry.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dateLabel =
        '${_raceDate.year}-${_raceDate.month.toString().padLeft(2, '0')}-${_raceDate.day.toString().padLeft(2, '0')}';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Race & Watch Setup'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : () => context.go(AppRoutes.dashboard),
            child: const Text('Skip'),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              bottomSafeAreaPadding(context, extra: AppSpacing.lg),
            ),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'TARGET RACE',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _raceNameController,
                        decoration: const InputDecoration(
                          labelText: 'Race Name',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v ?? '').trim().isEmpty
                            ? 'Enter a race name.'
                            : null,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          for (final entry in const [
                            (10.0, '10K'),
                            (21.1, '21.1K HM'),
                            (42.2, '42.2K FM'),
                          ])
                            ChoiceChip(
                              label: Text(entry.$2),
                              selected: _selectedDistanceKm == entry.$1,
                              onSelected: (_) {
                                setState(() => _selectedDistanceKm = entry.$1);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      OutlinedButton.icon(
                        onPressed: _pickRaceDate,
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        label: Text('Race Date: $dateLabel'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'HEART RATE CALIBRATION',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: _restingHrController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Resting HR',
                                suffixText: 'bpm',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                if (n == null || n < 30 || n > 120) {
                                  return '30–120';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: TextFormField(
                              controller: _maxHrController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Max HR',
                                suffixText: 'bpm',
                                border: OutlineInputBorder(),
                              ),
                              validator: (v) {
                                final n = int.tryParse((v ?? '').trim());
                                if (n == null || n < 100 || n > 230) {
                                  return '100–230';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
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
                            'Connect Intervals.icu',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: AppSpacing.xs,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.statusSuccess.withValues(
                                alpha: 0.14,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Free API',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: AppColors.statusSuccess,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Optional now (can also be connected later in Profile). '
                        'Find your Athlete ID and API Key in Intervals.icu -> '
                        'Settings -> Developer Settings.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _watchModelController,
                        decoration: const InputDecoration(
                          labelText: 'Watch Model',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _athleteIdController,
                        decoration: const InputDecoration(
                          labelText: 'Intervals.icu Athlete ID (e.g. i123456)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _apiKeyController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Intervals.icu API Key',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _errorMessage!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: _isSaving ? null : _completeSetup,
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Goal & Connect Watch'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
