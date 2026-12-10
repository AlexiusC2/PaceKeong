import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../data/shoes_repository.dart';
import '../domain/shoe.dart';
import 'shoe_editor_sheet.dart';

/// Shoe rotation manager tracking default-shoe auto-assignment and foam mileage.
class ShoesScreen extends ConsumerStatefulWidget {
  const ShoesScreen({super.key});

  @override
  ConsumerState<ShoesScreen> createState() => _ShoesScreenState();
}

class _ShoesScreenState extends ConsumerState<ShoesScreen> {
  String? _updatingShoeId;

  Future<void> _openAddShoe({required bool hasAnyShoe}) async {
    final saved = await showShoeEditorSheet(
      context,
      defaultSelectedByDefault: !hasAnyShoe,
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shoe added to your closet.')),
      );
    }
  }

  Future<void> _openEditShoe(Shoe shoe) async {
    final saved = await showShoeEditorSheet(context, initialShoe: shoe);
    if (saved == true && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Updated ${shoe.fullName}.')));
    }
  }

  Future<void> _setDefault(Shoe shoe) async {
    setState(() => _updatingShoeId = shoe.id);
    try {
      await ref.read(shoesRepositoryProvider).setDefaultShoe(shoe.id);
      ref.invalidate(shoesListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${shoe.fullName} is now your Default Running Shoe.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() => _updatingShoeId = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shoesAsync = ref.watch(shoesListProvider);
    final shoes = shoesAsync.asData?.value ?? const <Shoe>[];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shoe Closet'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.sm),
            child: TextButton.icon(
              onPressed: () => _openAddShoe(hasAnyShoe: shoes.isNotEmpty),
              icon: const Icon(Icons.add),
              label: const Text('Add Shoe'),
            ),
          ),
        ],
      ),
      body: shoesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyStateView(
          icon: Icons.error_outline,
          title: 'Unable to load shoes',
          description: error.toString(),
          actionLabel: 'Retry',
          onAction: () => ref.invalidate(shoesListProvider),
        ),
        data: (items) {
          if (items.isEmpty) {
            return EmptyStateView(
              icon: Icons.hiking_outlined,
              title: 'No running shoes added',
              description:
                  'Huawei Health does not track running shoes. Add your '
                  'rotation pairs and set a Default Shoe so PaceKeong '
                  'auto-logs mileage on every synced run.',
              actionLabel: 'Add Your First Shoe',
              onAction: () => _openAddShoe(hasAnyShoe: false),
            );
          }

          final activeShoes = items.where((s) => s.isActive).toList();
          final retiredShoes = items.where((s) => !s.isActive).toList();
          Shoe? defaultShoe;
          for (final shoe in activeShoes) {
            if (shoe.isDefault) {
              defaultShoe = shoe;
              break;
            }
          }

          return RefreshIndicator(
            onRefresh: () => ref.refresh(shoesListProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                _DefaultShoeBanner(defaultShoe: defaultShoe),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'ACTIVE ROTATION (${activeShoes.length})',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final shoe in activeShoes) ...[
                  _ShoeCard(
                    shoe: shoe,
                    isUpdating: _updatingShoeId == shoe.id,
                    onTap: () => _openEditShoe(shoe),
                    onSetDefault: shoe.isDefault
                        ? null
                        : () => _setDefault(shoe),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                if (retiredShoes.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'RETIRED (${retiredShoes.length})',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  for (final shoe in retiredShoes) ...[
                    _ShoeCard(
                      shoe: shoe,
                      isUpdating: _updatingShoeId == shoe.id,
                      onTap: () => _openEditShoe(shoe),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DefaultShoeBanner extends StatelessWidget {
  const _DefaultShoeBanner({required this.defaultShoe});

  final Shoe? defaultShoe;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasDefault = defaultShoe != null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                hasDefault ? Icons.star_rounded : Icons.info_outline_rounded,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasDefault
                        ? 'Default Shoe: ${defaultShoe!.fullName}'
                        : 'No Default Shoe Selected',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    hasDefault
                        ? 'Auto-assigned to newly synced Huawei Watch runs '
                              '(walks & strength excluded). Swap per run anytime.'
                        : 'Tap "Set Default" on any active pair so new synced '
                              'runs track foam mileage automatically.',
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

class _ShoeCard extends StatelessWidget {
  const _ShoeCard({
    required this.shoe,
    required this.isUpdating,
    required this.onTap,
    this.onSetDefault,
  });

  final Shoe shoe;
  final bool isUpdating;
  final VoidCallback onTap;
  final VoidCallback? onSetDefault;

  Color _wearColor() {
    if (shoe.wearFraction >= 0.9) {
      return AppColors.statusDanger;
    }
    if (shoe.wearFraction >= 0.75) {
      return AppColors.statusWarning;
    }
    return AppColors.statusSuccess;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wearColor = _wearColor();

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shoe.fullName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _StatusPill(
                              label: shoe.role.label,
                              color: theme.colorScheme.onSurfaceVariant,
                              backgroundColor:
                                  theme.colorScheme.surfaceContainer,
                            ),
                            if (shoe.isDefault)
                              _StatusPill(
                                label: '★ Default Shoe',
                                color: theme.colorScheme.primary,
                                backgroundColor: theme.colorScheme.primary
                                    .withValues(alpha: 0.14),
                              ),
                            if (!shoe.isActive)
                              _StatusPill(
                                label: 'Retired',
                                color: theme.colorScheme.onSurfaceVariant,
                                backgroundColor:
                                    theme.colorScheme.surfaceContainer,
                              ),
                            if (shoe.isNearRetirement && shoe.isActive)
                              _StatusPill(
                                label: '${shoe.wearPercent}% Wear',
                                color: wearColor,
                                backgroundColor: wearColor.withValues(
                                  alpha: 0.14,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (onSetDefault != null)
                    TextButton(
                      onPressed: isUpdating ? null : onSetDefault,
                      child: isUpdating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Set Default'),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: shoe.wearFraction,
                  minHeight: 8,
                  color: wearColor,
                  backgroundColor: theme.colorScheme.surfaceContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${shoe.currentKm.toStringAsFixed(1)} / '
                    '${shoe.maxKm.toStringAsFixed(0)} km',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    shoe.initialKm > 0
                        ? '${shoe.remainingKm.toStringAsFixed(0)} km left · '
                              'incl. ${shoe.initialKm.toStringAsFixed(0)} km initial'
                        : '${shoe.remainingKm.toStringAsFixed(0)} km left',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.color,
    required this.backgroundColor,
  });

  final String label;
  final Color color;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
