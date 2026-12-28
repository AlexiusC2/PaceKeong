import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../data/ai_coach_repository.dart';
import '../domain/ai_coach_models.dart';

/// Opens modal sheet `M7 · Connect Personal Gemini API Key (BYOK)`.
Future<bool?> showAiCoachKeySheet(
  BuildContext context, {
  AiCoachSettings? currentSettings,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => AiCoachKeySheet(currentSettings: currentSettings),
  );
}

class AiCoachKeySheet extends ConsumerStatefulWidget {
  const AiCoachKeySheet({super.key, this.currentSettings});

  final AiCoachSettings? currentSettings;

  @override
  ConsumerState<AiCoachKeySheet> createState() => _AiCoachKeySheetState();
}

class _AiCoachKeySheetState extends ConsumerState<AiCoachKeySheet> {
  final _apiKeyController = TextEditingController();
  late AiCoachModel _selectedModel;
  bool _obscureKey = true;
  bool _isBusy = false;
  String? _errorMessage;

  bool get _isConnected => widget.currentSettings?.isConnected ?? false;

  @override
  void initState() {
    super.initState();
    _selectedModel =
        widget.currentSettings?.model ?? AiCoachModel.gemini4Hydrogen;
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _apiKeyController.text.trim();
    if (key.isEmpty && !_isConnected) {
      setState(() {
        _errorMessage =
            'Paste your personal Gemini API Key from Google AI Studio.';
      });
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      final repo = ref.read(aiCoachRepositoryProvider);
      if (key.isNotEmpty) {
        await repo.connectKey(apiKey: key, model: _selectedModel);
      } else {
        await repo.updateModel(_selectedModel);
      }
      if (!mounted) return;
      ref.invalidate(aiCoachSettingsProvider);
      Navigator.of(context).pop(true);
    } on AiCoachException catch (err) {
      if (!mounted) return;
      setState(() => _errorMessage = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not save Gemini API Key. Check your connection.';
      });
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _disconnect() async {
    setState(() {
      _isBusy = true;
      _errorMessage = null;
    });

    try {
      await ref.read(aiCoachRepositoryProvider).disconnectKey();
      if (!mounted) return;
      ref.invalidate(aiCoachSettingsProvider);
      Navigator.of(context).pop(true);
    } on AiCoachException catch (err) {
      if (!mounted) return;
      setState(() => _errorMessage = err.message);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Could not remove saved key. Please retry.';
      });
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final bottomPadding = bottomSafeAreaPadding(context, extra: AppSpacing.lg);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.md,
        bottomPadding,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Connect Personal Gemini Key',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.statusSuccess.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'BYOK Free',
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
              'Bring your own free Gemini API Key so every runner uses their '
              'own personal Google AI Studio quota — zero shared usage.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'SELECT GEMINI MODEL',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            for (final model in AiCoachModel.values) ...[
              _ModelOptionCard(
                model: model,
                selected: _selectedModel == model,
                onTap: () => setState(() => _selectedModel = model),
              ),
              const SizedBox(height: AppSpacing.sm),
            ],
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _apiKeyController,
              obscureText: _obscureKey,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _isConnected
                    ? 'Replace Personal Gemini API Key (Optional)'
                    : 'Personal Gemini API Key',
                hintText: 'AIzaSy...',
                helperText: 'Create free key at aistudio.google.com/apikey',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscureKey ? 'Show key' : 'Hide key',
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  icon: Icon(
                    _obscureKey
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm + 2),
              decoration: BoxDecoration(
                color: AppColors.statusSuccess.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: AppColors.statusSuccess.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: AppColors.statusSuccess,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Encrypted with AES-256-GCM per account. Stored privately '
                      'and never shared with the developer or other runners.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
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
              onPressed: _isBusy ? null : _save,
              child: _isBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      _isConnected && _apiKeyController.text.trim().isEmpty
                          ? 'Save Model Preference'
                          : 'Verify & Encrypt Gemini Key',
                    ),
            ),
            if (_isConnected) ...[
              const SizedBox(height: AppSpacing.xs),
              TextButton.icon(
                onPressed: _isBusy ? null : _disconnect,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.statusDanger,
                ),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Remove Saved Key'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModelOptionCard extends StatelessWidget {
  const _ModelOptionCard({
    required this.model,
    required this.selected,
    required this.onTap,
  });

  final AiCoachModel model;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.sm + 4),
        decoration: BoxDecoration(
          color: selected
              ? colors.primary.withValues(alpha: 0.10)
              : colors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: selected ? colors.primary : colors.outline,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: selected ? colors.primary : colors.onSurfaceVariant,
              size: 20,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    model.label,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    model.tagline,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
