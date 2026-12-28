import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../activities/data/activities_repository.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../dashboard/domain/race_goal.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../sync/data/intervals_sync_repository.dart';
import '../../training_plan/data/training_plan_repository.dart';

/// Running focus (Daily Runner or Race Goal), HR zone calibration, and
/// Intervals.icu watch connection wizard (Figma A2).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

enum _TrainingFocus {
  daily(label: 'Daily Runner', distanceKm: 20.0),
  fiveK(label: '5K', distanceKm: 5.0),
  tenK(label: '10K', distanceKm: 10.0),
  halfMarathon(label: '21.1K HM', distanceKm: 21.1),
  marathon(label: '42.2K FM', distanceKm: 42.2);

  const _TrainingFocus({required this.label, required this.distanceKm});

  final String label;
  final double distanceKm;

  bool get isDaily => this == _TrainingFocus.daily;
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _raceNameController = TextEditingController(
    text: 'Daily Running Fitness',
  );
  final _restingHrController = TextEditingController(text: '54');
  final _maxHrController = TextEditingController(text: '188');
  final _athleteIdController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _watchModelController = TextEditingController(
    text: 'Huawei Watch Fit 5',
  );

  _TrainingFocus _focus = _TrainingFocus.daily;
  double _weeklyGoalKm = 20.0;
  DateTime _raceDate = DateTime.now().add(const Duration(days: 180));
  bool _hydratedGoal = false;
  bool _hydratedConnection = false;
  bool _isSaving = false;
  String? _errorMessage;

  void _hydrateFromGoal(RaceGoal? goal) {
    if (_hydratedGoal || goal == null) return;
    _hydratedGoal = true;
    _raceNameController.text = goal.raceName;
    if (goal.isDailyFitness) {
      _focus = _TrainingFocus.daily;
      final presets = [15.0, 20.0, 30.0, 40.0];
      _weeklyGoalKm = presets.reduce(
        (a, b) =>
            (a - goal.targetDistanceKm).abs() <=
                (b - goal.targetDistanceKm).abs()
            ? a
            : b,
      );
    } else {
      final d = goal.targetDistanceKm;
      _focus = d >= 35
          ? _TrainingFocus.marathon
          : d >= 18
          ? _TrainingFocus.halfMarathon
          : d >= 8
          ? _TrainingFocus.tenK
          : _TrainingFocus.fiveK;
      _raceDate = goal.raceDate;
    }
  }

  void _hydrateFromConnection(IntervalsConnectionStatus? conn) {
    if (_hydratedConnection || conn == null) return;
    _hydratedConnection = true;
    if (conn.watchModel.trim().isNotEmpty) {
      _watchModelController.text = conn.watchModel;
    }
    if (conn.athleteId.trim().isNotEmpty) {
      _athleteIdController.text = conn.athleteId;
    }
  }

  void _selectFocus(_TrainingFocus next) {
    setState(() {
      _focus = next;
      if (next.isDaily) {
        if (!_raceNameController.text.toLowerCase().contains('daily')) {
          _raceNameController.text = 'Daily Running Fitness';
        }
      } else if (_raceNameController.text.trim() == 'Daily Running Fitness' ||
          _raceNameController.text.trim().isEmpty) {
        _raceNameController.text = switch (next) {
          _TrainingFocus.fiveK => '5K Personal Best',
          _TrainingFocus.tenK => '10K City Run',
          _TrainingFocus.halfMarathon => 'Half Marathon Goal',
          _TrainingFocus.marathon => 'Full Marathon Goal',
          _TrainingFocus.daily => 'Daily Running Fitness',
        };
      }
    });
  }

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
      initialDate: _raceDate.isBefore(DateTime.now())
          ? DateTime.now()
          : _raceDate,
      firstDate: DateTime.now(),
      lastDate: DateTime(2030, 12, 31),
    );
    if (picked != null && mounted) {
      setState(() => _raceDate = picked);
    }
  }

  Future<void> _completeSetup() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final athleteId = _athleteIdController.text.trim();
    final apiKey = _apiKeyController.text.trim();
    if (athleteId.isEmpty != apiKey.isEmpty) {
      setState(() {
        _errorMessage =
            'Enter both Intervals.icu Athlete ID and API Key, or leave both blank to connect later.';
      });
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

      final effectiveDistance = _focus.isDaily
          ? _weeklyGoalKm
          : _focus.distanceKm;
      final effectiveDate = _focus.isDaily
          ? DateTime.now().add(const Duration(days: 365))
          : _raceDate;
      final targetTimeSec = _focus.isDaily
          ? (effectiveDistance * 390).round()
          : effectiveDistance >= 42
          ? 21600
          : effectiveDistance >= 21
          ? 10500
          : effectiveDistance >= 10
          ? 4200
          : 1950;

      await repo.saveRaceGoalAndHr(
        raceName: _raceNameController.text,
        raceDate: effectiveDate,
        distanceKm: effectiveDistance,
        targetTimeSec: targetTimeSec,
        restingHr: restingHr,
        maxHr: maxHr,
        focusType: _focus.isDaily ? 'daily' : 'race',
      );
      if (!mounted) return;
      ref.invalidate(activeRaceGoalProvider);
      ref.invalidate(trainingSessionsProvider);

      if (athleteId.isNotEmpty && apiKey.isNotEmpty) {
        await repo.connect(
          athleteId: athleteId,
          apiKey: apiKey,
          watchModel: _watchModelController.text,
        );
        if (!mounted) return;
        ref.invalidate(intervalsConnectionProvider);
        await repo.syncNow(days: 30);
        if (!mounted) return;
        ref.invalidate(intervalsConnectionProvider);
        ref.invalidate(activitiesListProvider);
        ref.invalidate(wellnessLogsProvider);
        ref.invalidate(shoesListProvider);
      }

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
    _hydrateFromGoal(ref.watch(activeRaceGoalProvider).asData?.value);
    _hydrateFromConnection(
      ref.watch(intervalsConnectionProvider).asData?.value,
    );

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
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            screenBottomSafeAreaPadding(context, extra: AppSpacing.lg),
          ),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'RUNNING FOCUS',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final item in _TrainingFocus.values)
                          ChoiceChip(
                            label: Text(item.label),
                            selected: _focus == item,
                            onSelected: (_) => _selectFocus(item),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TextFormField(
                      controller: _raceNameController,
                      decoration: InputDecoration(
                        labelText: _focus.isDaily
                            ? 'Training Focus Label'
                            : 'Race Name',
                        border: const OutlineInputBorder(),
                      ),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Enter a focus or race name.'
                          : null,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    if (_focus.isDaily) ...[
                      Text(
                        'WEEKLY DISTANCE TARGET',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.sm,
                        children: [
                          for (final km in const [15.0, 20.0, 30.0, 40.0])
                            ChoiceChip(
                              label: Text('${km.round()} km/wk'),
                              selected: _weeklyGoalKm == km,
                              onSelected: (_) =>
                                  setState(() => _weeklyGoalKm = km),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'No race date required — track daily runs, shoe '
                        'mileage, AI coaching & free Strava-style share cards.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ] else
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
                              final rhr = int.tryParse(
                                _restingHrController.text.trim(),
                              );
                              if (rhr != null && n <= rhr) {
                                return 'Must exceed Resting HR';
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
                        Expanded(
                          child: Text(
                            'Connect Intervals.icu',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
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
                  : const Text('Save Focus & Connect Watch'),
            ),
          ],
        ),
      ),
    );
  }
}
