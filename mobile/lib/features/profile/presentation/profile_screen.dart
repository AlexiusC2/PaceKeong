import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/routing/app_routes.dart';
import '../../../core/supabase/supabase_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/widgets/pacekeong_logo_mark.dart';
import '../../activities/data/activities_repository.dart';
import '../../ai_coach/data/ai_coach_repository.dart';
import '../../ai_coach/presentation/ai_coach_key_sheet.dart';
import '../../dashboard/data/dashboard_repository.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../sync/data/auto_sync_controller.dart';
import '../../sync/data/intervals_sync_repository.dart';

/// User profile, Intervals.icu watch sync hub, HR zones, and appearance settings (Figma B6).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _athleteIdController = TextEditingController();
  final _apiKeyController = TextEditingController();
  final _watchModelController = TextEditingController(
    text: 'Huawei Watch Fit 5',
  );

  bool _showConnectForm = false;
  bool _isBusy = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _athleteIdController.dispose();
    _apiKeyController.dispose();
    _watchModelController.dispose();
    super.dispose();
  }

  Future<void> _connectWatch() async {
    final athleteId = _athleteIdController.text.trim();
    final apiKey = _apiKeyController.text.trim();
    if (athleteId.isEmpty || apiKey.isEmpty) {
      setState(() {
        _isError = true;
        _statusMessage =
            'Enter both your Intervals.icu Athlete ID and API Key.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _isError = false;
      _statusMessage = null;
    });

    try {
      final repo = ref.read(intervalsSyncRepositoryProvider);
      final name = await repo.connect(
        athleteId: athleteId,
        apiKey: apiKey,
        watchModel: _watchModelController.text,
      );
      _apiKeyController.clear();
      if (!mounted) return;
      ref.invalidate(intervalsConnectionProvider);
      setState(() {
        _showConnectForm = false;
        _statusMessage =
            'Connected${name != null ? ' as $name' : ''}. Tap Sync Now to pull runs.';
      });
    } on SyncException catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Failed to verify Intervals.icu credentials.';
      });
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _syncNow() async {
    setState(() {
      _isBusy = true;
      _isError = false;
      _statusMessage = null;
    });

    try {
      final summary = await ref
          .read(intervalsSyncRepositoryProvider)
          .syncNow(days: 30);
      if (!mounted) return;
      ref.invalidate(intervalsConnectionProvider);
      ref.invalidate(activitiesListProvider);
      ref.invalidate(wellnessLogsProvider);
      ref.invalidate(shoesListProvider);
      setState(() {
        _statusMessage =
            'Synced ${summary.syncedActivities} runs and '
            '${summary.syncedWellnessDays} wellness days.';
      });
    } on SyncException catch (err) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isError = true;
        _statusMessage = 'Watch sync failed. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _signOut() async {
    final client = ref.read(supabaseClientProvider);
    await client?.auth.signOut();
    if (!mounted) return;
    ref.invalidate(autoSyncControllerProvider);
    setState(() {
      _showConnectForm = false;
      _statusMessage = null;
      _isError = false;
    });
    context.go(AppRoutes.welcome);
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final user = ref.watch(currentUserProvider);
    final connectionAsync = ref.watch(intervalsConnectionProvider);
    final aiCoachAsync = ref.watch(aiCoachSettingsProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    const PaceKeongLogoMark(size: 44, radius: 12),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.email ?? 'Offline Preview Runner',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user != null
                                ? 'Signed in with Supabase Auth'
                                : 'Sign in to enable cloud sync & watch telemetry',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (user != null)
                      TextButton(
                        onPressed: _signOut,
                        child: const Text('Sign Out'),
                      )
                    else
                      TextButton(
                        onPressed: () => context.push(AppRoutes.welcome),
                        child: const Text('Sign In'),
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
                          child: Row(
                            children: [
                              Icon(
                                Icons.watch_outlined,
                                size: 20,
                                color: colors.primary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: Text(
                                  'Intervals.icu Sync',
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        connectionAsync.when(
                          data: (conn) {
                            final connected = conn?.isConnected == true;
                            final color = connected
                                ? AppColors.statusSuccess
                                : colors.onSurfaceVariant;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                connected ? 'Connected' : 'Not Connected',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            );
                          },
                          loading: () => const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          error: (_, _) => const SizedBox.shrink(),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Huawei Watch Fit 5 -> Huawei Health -> Intervals.icu '
                      '(Auto-sync activities, splits, GPS polyline & wellness).',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (_showConnectForm) ...[
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _watchModelController,
                        decoration: const InputDecoration(
                          labelText: 'Watch Model',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _athleteIdController,
                        decoration: const InputDecoration(
                          labelText: 'Athlete ID (e.g. i123456)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _apiKeyController,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Personal API Key',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isBusy
                                  ? null
                                  : () => setState(
                                      () => _showConnectForm = false,
                                    ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: FilledButton(
                              onPressed: _isBusy ? null : _connectWatch,
                              child: const Text('Verify & Save'),
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isBusy
                                  ? null
                                  : () =>
                                        setState(() => _showConnectForm = true),
                              child: const Text('Configure Key'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: _isBusy ? null : _syncNow,
                              icon: _isBusy
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.sync_rounded, size: 18),
                              label: const Text('Sync Now'),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_statusMessage != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _statusMessage!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _isError
                              ? colors.error
                              : AppColors.statusSuccess,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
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
                          child: Row(
                            children: [
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 20,
                                color: colors.primary,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Flexible(
                                child: Text(
                                  'AI Coach (BYOK · Gemini)',
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        aiCoachAsync.when(
                          data: (settings) {
                            final connected = settings.isConnected;
                            final color = connected
                                ? AppColors.statusSuccess
                                : colors.onSurfaceVariant;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.sm,
                                vertical: AppSpacing.xs,
                              ),
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                connected ? 'Connected' : 'Not Connected',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: color,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            );
                          },
                          loading: () => const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          error: (_, _) => const SizedBox.shrink(),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      aiCoachAsync.asData?.value.isConnected == true
                          ? 'Active model: ${aiCoachAsync.asData!.value.model.label}. '
                                'Uses only your personal Google AI Studio quota.'
                          : 'Connect your own free Gemini API Key so every runner '
                                'chats with AI Coach on their personal quota.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () async {
                              final saved = await showAiCoachKeySheet(
                                context,
                                currentSettings: aiCoachAsync.asData?.value,
                              );
                              if (saved == true && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'AI Coach Gemini key updated.',
                                    ),
                                  ),
                                );
                              }
                            },
                            child: const Text('Setup Gemini Key'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: () => context.push(AppRoutes.aiCoach),
                            icon: const Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Open AI Chat'),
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
                          'Race & HR Setup',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton(
                          onPressed: () => context.push(AppRoutes.onboarding),
                          child: const Text('Edit Wizard'),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Row(
                      children: [
                        Expanded(
                          flex: 15,
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          flex: 30,
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppColors.statusSuccess,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          flex: 25,
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppColors.statusWarning,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          flex: 18,
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: colors.primary,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          flex: 12,
                          child: Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: AppColors.statusDanger,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Z1 Recovery · Z2 Aerobic · Z3 Tempo · Z4 Threshold · Z5 Peak',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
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
                      'Appearance',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('System'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (selection) {
                        ref
                            .read(themeModeProvider.notifier)
                            .setThemeMode(selection.first);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
