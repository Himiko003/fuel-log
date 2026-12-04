import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/tables/vehicles_table.dart';
import '../../../core/providers/preferences_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/numeric_input_formatters.dart';
import '../../../core/utils/validators.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';

/// Initial vehicle registration screen shown after onboarding or when no vehicles exist.
class VehicleSetupScreen extends ConsumerStatefulWidget {
  const VehicleSetupScreen({super.key});

  @override
  ConsumerState<VehicleSetupScreen> createState() => _VehicleSetupScreenState();
}

class _VehicleSetupScreenState extends ConsumerState<VehicleSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _plateController = TextEditingController();
  final _odometerController = TextEditingController(text: '0');
  final _tankController = TextEditingController();

  VehicleType _selectedType = VehicleType.car;
  String _selectedFuelType = 'Pertamax';
  bool _isSubmitting = false;

  static const List<String> _fuelOptions = [
    'Pertalite',
    'Pertamax',
    'Pertamax Turbo',
    'Solar',
    'Dexlite',
    'Lainnya',
  ];

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _plateController.dispose();
    _odometerController.dispose();
    _tankController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _isSubmitting) return;

    setState(() => _isSubmitting = true);

    try {
      final odometer = AppFormatters.parseInteger(_odometerController.text)!;
      final tankCapacity = AppFormatters.parseDecimal(_tankController.text);

      final vehicleId = await ref
          .read(vehicleRepositoryProvider)
          .createVehicle(
            name: _nameController.text,
            type: _selectedType,
            brand: _brandController.text,
            model: _modelController.text,
            plateNumber: _plateController.text,
            fuelType: _selectedFuelType,
            initialOdometer: odometer,
            tankCapacity: tankCapacity,
          );

      await ref
          .read(activeVehicleIdProvider.notifier)
          .setActiveVehicleId(vehicleId);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.vehicleSavedMessage)),
      );
      context.go(AppRoutes.home);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(AppStrings.vehicleSaveError)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text(AppStrings.vehicleSetupTitle)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.vehicleSetupSubtitle,
                      style: theme.textTheme.bodyMedium,
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    Text(
                      AppStrings.vehicleTypeLabel,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    _VehicleTypeSelector(
                      selected: _selectedType,
                      onChanged: (type) => setState(() => _selectedType = type),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _LabeledField(
                      label: AppStrings.vehicleNameLabel,
                      child: TextFormField(
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          hintText: AppStrings.vehicleNameHint,
                        ),
                        validator: (value) =>
                            AppValidators.validateRequiredText(
                              value,
                              AppStrings.vehicleNameLabel,
                            ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final brandField = _LabeledField(
                          label: AppStrings.vehicleBrandLabel,
                          child: TextFormField(
                            controller: _brandController,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: AppStrings.vehicleBrandHint,
                            ),
                          ),
                        );
                        final modelField = _LabeledField(
                          label: AppStrings.vehicleModelLabel,
                          child: TextFormField(
                            controller: _modelController,
                            textInputAction: TextInputAction.next,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: AppStrings.vehicleModelHint,
                            ),
                          ),
                        );

                        if (constraints.maxWidth < 340) {
                          return Column(
                            children: [
                              brandField,
                              const SizedBox(height: AppSpacing.lg),
                              modelField,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: brandField),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(child: modelField),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _LabeledField(
                      label: AppStrings.vehiclePlateLabel,
                      child: TextFormField(
                        controller: _plateController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          hintText: AppStrings.vehiclePlateHint,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      AppStrings.vehicleFuelTypeLabel,
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: _fuelOptions.map((fuel) {
                        final selected = _selectedFuelType == fuel;
                        return ChoiceChip(
                          label: Text(fuel),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedFuelType = fuel),
                          materialTapTargetSize: MaterialTapTargetSize.padded,
                          selectedColor: theme.colorScheme.primaryContainer,
                          labelStyle: theme.textTheme.labelLarge?.copyWith(
                            color: selected
                                ? theme.colorScheme.onPrimaryContainer
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          side: BorderSide(
                            color: selected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.outline,
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _LabeledField(
                      label: AppStrings.vehicleOdometerLabel,
                      child: TextFormField(
                        controller: _odometerController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        inputFormatters: const [
                          IndonesianIntegerInputFormatter(),
                        ],
                        style: AppTypography.tabular(
                          theme.textTheme.bodyLarge!,
                        ),
                        decoration: const InputDecoration(
                          hintText: AppStrings.vehicleOdometerHint,
                          suffixText: 'km',
                        ),
                        validator: (value) {
                          final raw = value?.trim() ?? '';
                          if (raw.isEmpty) {
                            return 'Odometer awal wajib diisi';
                          }
                          final parsed = AppFormatters.parseInteger(raw);
                          return AppValidators.validateNonNegativeInt(
                            parsed,
                            'Odometer awal',
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    _LabeledField(
                      label: AppStrings.vehicleTankLabel,
                      child: TextFormField(
                        controller: _tankController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        textInputAction: TextInputAction.done,
                        inputFormatters: const [
                          IndonesianDecimalInputFormatter(),
                        ],
                        style: AppTypography.tabular(
                          theme.textTheme.bodyLarge!,
                        ),
                        decoration: const InputDecoration(
                          hintText: AppStrings.vehicleTankHint,
                          suffixText: 'L',
                        ),
                        validator: (value) {
                          final raw = value?.trim() ?? '';
                          if (raw.isEmpty) return null;
                          final parsed = AppFormatters.parseDecimal(raw);
                          return AppValidators.validatePositiveDouble(
                            parsed,
                            'Kapasitas tangki',
                          );
                        },
                        onFieldSubmitted: (_) => _submit(),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _isSubmitting ? null : _submit,
                        child: _isSubmitting
                            ? Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: theme.colorScheme.onPrimary,
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  const Text(AppStrings.vehicleSavingButton),
                                ],
                              )
                            : const Text(AppStrings.vehicleSaveButton),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LabeledField extends StatelessWidget {
  const _LabeledField({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: theme.textTheme.labelLarge),
        const SizedBox(height: AppSpacing.sm),
        child,
      ],
    );
  }
}

class _VehicleTypeSelector extends StatelessWidget {
  const _VehicleTypeSelector({required this.selected, required this.onChanged});

  final VehicleType selected;
  final ValueChanged<VehicleType> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _TypeOptionCard(
            icon: LucideIcons.car,
            label: AppStrings.vehicleTypeCar,
            isSelected: selected == VehicleType.car,
            onTap: () => onChanged(VehicleType.car),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _TypeOptionCard(
            icon: LucideIcons.bike,
            label: AppStrings.vehicleTypeMotorcycle,
            isSelected: selected == VehicleType.motorcycle,
            onTap: () => onChanged(VehicleType.motorcycle),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _TypeOptionCard(
            icon: LucideIcons.truck,
            label: AppStrings.vehicleTypeOther,
            isSelected: selected == VehicleType.other,
            onTap: () => onChanged(VehicleType.other),
          ),
        ),
      ],
    );
  }
}

class _TypeOptionCard extends StatelessWidget {
  const _TypeOptionCard({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: Material(
        color: isSelected
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(
                color: isSelected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outline,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: isSelected
                      ? theme.colorScheme.onPrimaryContainer
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: isSelected
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
