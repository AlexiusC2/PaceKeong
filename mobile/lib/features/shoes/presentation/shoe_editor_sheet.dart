import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_tokens.dart';
import '../data/shoes_repository.dart';
import '../domain/shoe.dart';

/// Opens the Add/Edit Running Shoe modal bottom sheet (`M2`).
Future<bool?> showShoeEditorSheet(
  BuildContext context, {
  Shoe? initialShoe,
  bool defaultSelectedByDefault = false,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => ShoeEditorSheet(
      initialShoe: initialShoe,
      defaultSelectedByDefault: defaultSelectedByDefault,
    ),
  );
}

class ShoeEditorSheet extends ConsumerStatefulWidget {
  const ShoeEditorSheet({
    super.key,
    this.initialShoe,
    this.defaultSelectedByDefault = false,
  });

  final Shoe? initialShoe;
  final bool defaultSelectedByDefault;

  @override
  ConsumerState<ShoeEditorSheet> createState() => _ShoeEditorSheetState();
}

class _ShoeEditorSheetState extends ConsumerState<ShoeEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _brandController;
  late final TextEditingController _modelController;
  late final TextEditingController _initialKmController;
  late final TextEditingController _maxKmController;

  late ShoeRole _selectedRole;
  late bool _setAsDefault;
  late bool _isActive;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _isEditing => widget.initialShoe != null;

  @override
  void initState() {
    super.initState();
    final shoe = widget.initialShoe;
    _brandController = TextEditingController(text: shoe?.brand ?? '');
    _modelController = TextEditingController(text: shoe?.model ?? '');
    _initialKmController = TextEditingController(
      text: shoe != null ? _formatKmInput(shoe.initialKm) : '0',
    );
    _maxKmController = TextEditingController(
      text: shoe != null ? _formatKmInput(shoe.maxKm) : '600',
    );
    _selectedRole = shoe?.role ?? ShoeRole.easy;
    _setAsDefault = shoe?.isDefault ?? widget.defaultSelectedByDefault;
    _isActive = shoe?.isActive ?? true;
  }

  String _formatKmInput(double value) {
    return value == value.roundToDouble()
        ? value.round().toString()
        : value.toStringAsFixed(1);
  }

  @override
  void dispose() {
    _brandController.dispose();
    _modelController.dispose();
    _initialKmController.dispose();
    _maxKmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final initialKm =
        double.tryParse(
          _initialKmController.text.trim().replaceAll(',', '.'),
        ) ??
        0;
    final maxKm =
        double.tryParse(_maxKmController.text.trim().replaceAll(',', '.')) ??
        600;

    try {
      final repo = ref.read(shoesRepositoryProvider);
      if (_isEditing) {
        await repo.updateShoe(
          shoeId: widget.initialShoe!.id,
          brand: _brandController.text,
          model: _modelController.text,
          role: _selectedRole,
          initialKm: initialKm,
          maxKm: maxKm,
          isActive: _isActive,
          setAsDefault: _isActive && _setAsDefault,
        );
      } else {
        await repo.createShoe(
          brand: _brandController.text,
          model: _modelController.text,
          role: _selectedRole,
          initialKm: initialKm,
          maxKm: maxKm,
          setAsDefault: _setAsDefault,
        );
      }
      ref.invalidate(shoesListProvider);
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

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
                  _isEditing ? 'Edit Running Shoe' : 'Add Running Shoe',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Include prior mileage (Initial KM) if you wore this pair before '
                  'PaceKeong. Synced Huawei runs add mileage automatically.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _brandController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Brand',
                          hintText: 'e.g. ASICS',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter brand.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextFormField(
                        controller: _modelController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Model',
                          hintText: 'e.g. Novablast 5',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter model.';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Primary Role',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final role in ShoeRole.values)
                      ChoiceChip(
                        label: Text(role.label),
                        selected: _selectedRole == role,
                        onSelected: (_) => setState(() => _selectedRole = role),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _initialKmController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Initial KM',
                          suffixText: 'km',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final parsed = double.tryParse(
                            (value ?? '').trim().replaceAll(',', '.'),
                          );
                          if (parsed == null || parsed < 0) {
                            return 'Must be 0 or more.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextFormField(
                        controller: _maxKmController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Max Lifespan',
                          suffixText: 'km',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final parsed = double.tryParse(
                            (value ?? '').trim().replaceAll(',', '.'),
                          );
                          if (parsed == null || parsed <= 0) {
                            return 'Must be > 0.';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _isActive && _setAsDefault,
                  onChanged: _isActive
                      ? (value) => setState(() => _setAsDefault = value)
                      : null,
                  title: const Text('Set as Default Running Shoe'),
                  subtitle: const Text(
                    'Auto-assigned to newly synced Huawei Watch runs',
                  ),
                ),
                if (_isEditing)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: !_isActive,
                    onChanged: (retired) {
                      setState(() {
                        _isActive = !retired;
                        if (retired) {
                          _setAsDefault = false;
                        }
                      });
                    },
                    title: const Text('Retire this shoe'),
                    subtitle: const Text(
                      'Keeps historical mileage without showing in active rotation',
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
                  onPressed: _isSaving ? null : _submit,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          _isEditing ? 'Save Changes' : 'Save Shoe to Closet',
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
