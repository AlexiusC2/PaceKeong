import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../activities/data/activities_repository.dart';
import '../../activities/domain/running_activity.dart';
import '../data/ai_coach_repository.dart';
import '../domain/ai_coach_models.dart';
import 'ai_coach_key_sheet.dart';

const _defaultPrompts = <String>[
  'Analisis lari terakhir saya',
  'Apakah saya siap latihan hari ini?',
  'Kenapa cardiac drift saya naik?',
  'Saran rotasi sepatu & recovery',
];

/// Interactive BYOK Gemini AI Coach Chat (`C7`) with opt-in empty state (`E5`).
class AiCoachChatScreen extends ConsumerStatefulWidget {
  const AiCoachChatScreen({
    super.key,
    this.initialActivityId,
    this.initialPrompt,
  });

  final String? initialActivityId;
  final String? initialPrompt;

  @override
  ConsumerState<AiCoachChatScreen> createState() => _AiCoachChatScreenState();
}

class _AiCoachChatScreenState extends ConsumerState<AiCoachChatScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  String? _focusedActivityId;
  bool _isSending = false;
  String? _pendingUserMessage;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _focusedActivityId = widget.initialActivityId;
    if (widget.initialPrompt != null &&
        widget.initialPrompt!.trim().isNotEmpty) {
      _inputController.text = widget.initialPrompt!.trim();
    }
    _scrollToBottom(animate: false);
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) {
        return;
      }
      final target = _scrollController.position.maxScrollExtent;
      if (animate) {
        _scrollController.animateTo(
          target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOut,
        );
      } else {
        _scrollController.jumpTo(target);
      }
    });
  }

  Future<void> _openKeyModal(AiCoachSettings? current) async {
    final updated = await showAiCoachKeySheet(
      context,
      currentSettings: current,
    );
    if (updated == true && mounted) {
      ref.invalidate(aiCoachSettingsProvider);
      ref.invalidate(aiCoachMessagesProvider);
    }
  }

  Future<void> _send([String? quickPrompt]) async {
    final text = (quickPrompt ?? _inputController.text).trim();
    if (text.isEmpty || _isSending) {
      return;
    }

    setState(() {
      _isSending = true;
      _pendingUserMessage = text;
      _errorMessage = null;
    });
    _scrollToBottom();

    try {
      await ref
          .read(aiCoachRepositoryProvider)
          .sendMessage(message: text, activityId: _focusedActivityId);
      if (!mounted) return;
      if (quickPrompt == null) {
        _inputController.clear();
      }
      setState(() => _pendingUserMessage = null);
      ref.invalidate(aiCoachMessagesProvider);
    } on AiCoachException catch (err) {
      if (!mounted) return;
      setState(() {
        _pendingUserMessage = null;
        _errorMessage = err.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pendingUserMessage = null;
        _errorMessage = 'Could not reach AI Coach. Check your connection.';
      });
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear AI Coach Chat?'),
        content: const Text(
          'This removes your saved AI Coach messages from PaceKeong. '
          'Your running data and Gemini key stay untouched.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear Chat'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }

    try {
      await ref.read(aiCoachRepositoryProvider).clearHistory();
      if (!mounted) return;
      ref.invalidate(aiCoachMessagesProvider);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AsyncValue<List<AiCoachMessage>>>(aiCoachMessagesProvider, (
      previous,
      next,
    ) {
      if (next.hasValue && next.value!.isNotEmpty) {
        _scrollToBottom(animate: previous?.hasValue == true);
      }
    });

    final settingsAsync = ref.watch(aiCoachSettingsProvider);
    final messagesAsync = ref.watch(aiCoachMessagesProvider);
    final activities =
        ref.watch(activitiesListProvider).asData?.value ??
        const <RunningActivity>[];

    RunningActivity? focusedRun;
    if (_focusedActivityId != null) {
      for (final act in activities) {
        if (act.id == _focusedActivityId) {
          focusedRun = act;
          break;
        }
      }
    }

    final settings = settingsAsync.asData?.value;
    final isConnected = settings?.isConnected ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Coach'),
        actions: [
          if (isConnected && settings != null) ...[
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs),
              child: ActionChip(
                visualDensity: VisualDensity.compact,
                avatar: Icon(
                  Icons.auto_awesome_rounded,
                  size: 16,
                  color: Theme.of(context).colorScheme.primary,
                ),
                label: Text(settings.model.shortLabel),
                onPressed: () => _openKeyModal(settings),
              ),
            ),
            IconButton(
              tooltip: 'Clear chat history',
              onPressed: _isSending ? null : _clearHistory,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
          ] else
            IconButton(
              tooltip: 'Configure Gemini API Key',
              onPressed: () => _openKeyModal(settings),
              icon: const Icon(Icons.key_outlined),
            ),
        ],
      ),
      body: settingsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Unable to load AI Coach settings',
          description: error.toString(),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(aiCoachSettingsProvider),
        ),
        data: (loadedSettings) {
          if (!loadedSettings.isConnected) {
            return _ByokOptInView(
              onConfigureKey: () => _openKeyModal(loadedSettings),
            );
          }

          return Column(
            children: [
              if (focusedRun != null)
                _RunContextBanner(
                  activity: focusedRun,
                  onClear: () => setState(() => _focusedActivityId = null),
                ),
              Expanded(
                child: messagesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => EmptyStateView(
                    icon: Icons.cloud_off_outlined,
                    title: 'Could not load chat history',
                    description: error.toString(),
                    actionLabel: 'Retry',
                    onAction: () => ref.invalidate(aiCoachMessagesProvider),
                  ),
                  data: (messages) => _ChatMessageList(
                    scrollController: _scrollController,
                    messages: messages,
                    pendingUserMessage: _pendingUserMessage,
                    isSending: _isSending,
                    focusedRun: focusedRun,
                    onPickPrompt: _send,
                  ),
                ),
              ),
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    0,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(AppSpacing.sm),
                    decoration: BoxDecoration(
                      color: AppColors.statusDanger.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                    ),
                    child: Text(
                      _errorMessage!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.statusDanger,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              _ChatComposer(
                controller: _inputController,
                isSending: _isSending,
                onSend: () => _send(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Friendly opt-in screen (`E5`) shown before a user adds their personal Gemini key.
class _ByokOptInView extends StatelessWidget {
  const _ByokOptInView({required this.onConfigureKey});

  final VoidCallback onConfigureKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        screenBottomSafeAreaPadding(context, extra: AppSpacing.lg),
      ),
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.darkBackground,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.darkBorder),
          ),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.brandPrimaryDark.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.brandPrimaryDark,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'PACEKEONG AI COACH',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: AppColors.brandPrimaryDark,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                        Text(
                          'Your Personal Running Coach (BYOK)',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColors.darkTextPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Ask anything about your recent runs, splits, cardiac drift, '
                'sleep/HRV readiness, shoe rotation, or daily training plan — '
                'powered by your own free Gemini API Key.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.darkTextSecondary,
                ),
              ),
            ],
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
                  'HOW TO ENABLE IN 30 SECONDS',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const _OptInStep(
                  number: '1',
                  title: 'Open Google AI Studio (Free)',
                  subtitle: 'Visit aistudio.google.com/apikey and sign in.',
                ),
                const Divider(),
                const _OptInStep(
                  number: '2',
                  title: 'Create your personal Gemini API Key',
                  subtitle:
                      'Supports Gemini 4 Hydrogen (default) or Gemini 3.5 Flash-Lite.',
                ),
                const Divider(),
                const _OptInStep(
                  number: '3',
                  title: 'Paste key securely in PaceKeong',
                  subtitle:
                      'Encrypted per account — friends never share your quota.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: onConfigureKey,
          icon: const Icon(Icons.key_rounded),
          label: const Text('Configure My Gemini API Key'),
        ),
      ],
    );
  }
}

class _OptInStep extends StatelessWidget {
  const _OptInStep({
    required this.number,
    required this.title,
    required this.subtitle,
  });

  final String number;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 15,
        backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.14),
        child: Text(
          number,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      title: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _RunContextBanner extends StatelessWidget {
  const _RunContextBanner({required this.activity, required this.onClear});

  final RunningActivity activity;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final drift = activity.cardiacDriftPct;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.directions_run_rounded,
            size: 18,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'Context: ${activity.title} · '
              '${activity.distanceKm.toStringAsFixed(2)} km · '
              '${activity.formattedPace}'
              '${drift != null ? ' · Drift ${drift >= 0 ? '+' : ''}${drift.toStringAsFixed(1)}%' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Remove run focus',
            visualDensity: VisualDensity.compact,
            onPressed: onClear,
            icon: const Icon(Icons.close_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}

class _ChatMessageList extends StatelessWidget {
  const _ChatMessageList({
    required this.scrollController,
    required this.messages,
    required this.pendingUserMessage,
    required this.isSending,
    required this.focusedRun,
    required this.onPickPrompt,
  });

  final ScrollController scrollController;
  final List<AiCoachMessage> messages;
  final String? pendingUserMessage;
  final bool isSending;
  final RunningActivity? focusedRun;
  final ValueChanged<String> onPickPrompt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompts = focusedRun != null
        ? [
            'Analisis splits, pace, dan HR di lari "${focusedRun!.title}" ini',
            'Kenapa cardiac drift saya muncul dan cara memperbaikinya?',
            'Latihan apa yang cocok besok setelah lari ini?',
          ]
        : _defaultPrompts;

    if (messages.isEmpty && pendingUserMessage == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'AI COACH · DATA-GROUNDED',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    'Halo! Saya sudah membaca riwayat lari Huawei Watch, '
                    'readiness harian, sepatu, dan jadwal latihanmu. Mau bahas apa hari ini?',
                    style: theme.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final prompt in prompts)
                        ActionChip(
                          label: Text(prompt),
                          onPressed: () => onPickPrompt(prompt),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    final itemCount =
        messages.length +
        (pendingUserMessage != null ? 1 : 0) +
        (isSending ? 1 : 0);

    return ListView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(AppSpacing.md),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index < messages.length) {
          return _MessageBubble(message: messages[index]);
        }
        var offset = index - messages.length;
        if (pendingUserMessage != null) {
          if (offset == 0) {
            return _MessageBubble(
              message: AiCoachMessage(
                id: 'pending-user',
                role: 'user',
                content: pendingUserMessage!,
                modelId: AiCoachModel.gemini4Hydrogen.id,
                createdAt: DateTime.now(),
              ),
            );
          }
          offset -= 1;
        }
        return const _TypingBubble();
      },
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final AiCoachMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isUser = message.isUser;

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isUser ? colors.primary : colors.surface,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(AppRadius.md),
            topRight: const Radius.circular(AppRadius.md),
            bottomLeft: Radius.circular(isUser ? AppRadius.md : 4),
            bottomRight: Radius.circular(isUser ? 4 : AppRadius.md),
          ),
          border: isUser ? null : Border.all(color: colors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[
              Text(
                'AI COACH · ${message.model.shortLabel.toUpperCase()}',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.4,
                ),
              ),
              const SizedBox(height: 6),
            ],
            SelectableText(
              message.content,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isUser ? colors.onPrimary : colors.onSurface,
                height: 1.45,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: AppSpacing.sm),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm + 4,
        ),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Analyzing your Huawei Watch telemetry…',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.isSending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool isSending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPadding = screenBottomSafeAreaPadding(
      context,
      extra: AppSpacing.sm,
    );

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        bottomPadding,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: const InputDecoration(
                hintText: 'Tanya AI Coach tentang lari atau recovery…',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton.filled(
            tooltip: 'Send message',
            onPressed: isSending ? null : onSend,
            icon: const Icon(Icons.arrow_upward_rounded),
          ),
        ],
      ),
    );
  }
}
