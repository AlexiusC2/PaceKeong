import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../shoes/data/shoes_repository.dart';
import '../../shoes/domain/shoe.dart';
import '../data/activities_repository.dart';
import '../domain/running_activity.dart';

/// Opens the Per-Run Shoe Switcher bottom sheet (`M1`).
Future<bool?> showShoeSwitcherSheet(
  BuildContext context, {
  required RunningActivity activity,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ShoeSwitcherSheet(activity: activity),
  );
}

class ShoeSwitcherSheet extends ConsumerStatefulWidget {
  const ShoeSwitcherSheet({super.key, required this.activity});

  final RunningActivity activity;

  @override
  ConsumerState<ShoeSwitcherSheet> createState() => _ShoeSwitcherSheetState();
}

class _ShoeSwitcherSheetState extends ConsumerState<ShoeSwitcherSheet> {
  late String? _selectedShoeId;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _selectedShoeId = widget.activity.shoeId;
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(activitiesRepositoryProvider)
          .updateActivityShoe(
            activityId: widget.activity.id,
            shoeId: _selectedShoeId,
          );
      ref.invalidate(activitiesListProvider);
      ref.invalidate(shoesListProvider);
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
    final shoes = ref.watch(shoesListProvider).asData?.value ?? const <Shoe>[];
    final activeShoes = shoes.where((s) => s.isActive).toList(growable: false);

    Shoe? selectedShoe;
    for (final s in shoes) {
      if (s.id == _selectedShoeId) {
        selectedShoe = s;
        break;
      }
    }

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Change Shoe for This Run',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Huawei Health has no shoe picker. Changing this pair '
              'automatically recalculates mileage on both shoes.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (activeShoes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Text(
                  'No active running shoes yet. Add a pair in the Shoe Closet tab.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final shoe in activeShoes) ...[
                      _ShoeOptionTile(
                        shoe: shoe,
                        isSelected: _selectedShoeId == shoe.id,
                        onTap: () => setState(() => _selectedShoeId = shoe.id),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    _UnassignedTile(
                      isSelected: _selectedShoeId == null,
                      onTap: () => setState(() => _selectedShoeId = null),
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
              onPressed: _isSaving || activeShoes.isEmpty ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      selectedShoe != null
                          ? 'Update Run Shoe (+${widget.activity.distanceKm.toStringAsFixed(2)} km to ${selectedShoe.model})'
                          : 'Clear Shoe Assignment',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShoeOptionTile extends StatelessWidget {
  const _ShoeOptionTile({
    required this.shoe,
    required this.isSelected,
    required this.onTap,
  });

  final Shoe shoe;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.10)
              : theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: isSelected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          shoe.fullName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (shoe.isDefault) ...[
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          '★ Default',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${shoe.currentKm.toStringAsFixed(0)} / '
                    '${shoe.maxKm.toStringAsFixed(0)} km · ${shoe.role.label}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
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

class _UnassignedTile extends StatelessWidget {
  const _UnassignedTile({required this.isSelected, required this.onTap});

  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.md),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: isSelected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'No shoe assigned',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
