import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/vehicles_table.dart';
import '../../../core/providers/preferences_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/numeric_input_formatters.dart';
import '../../../core/utils/validators.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';

/// Initial vehicle registration screen shown after onboarding or when no vehicles exist.
class VehicleSetupScreen extends ConsumerStatefulWidget {
  const VehicleSetupScreen({super.key, this.fromGarage = false, this.editing});

  final bool fromGarage;
  final Vehicle? editing;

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

  late final Object _initialValues;
  late final String _initialTankText;
  bool _discardDialogOpen = false;
  bool get _isEditing => widget.editing != null;

  Object get _formValues => (
    _nameController.text.trim(),
    _brandController.text.trim(),
    _modelController.text.trim(),
    _plateController.text.trim().toUpperCase(),
    _odometerController.text,
    _tankController.text,
    _selectedType,
    _selectedFuelType,
  );

  @override
  void initState() {
    super.initState();
    final vehicle = widget.editing;
    if (vehicle != null) {
      _nameController.text = vehicle.name;
      _brandController.text = vehicle.brand ?? '';
      _modelController.text = vehicle.model ?? '';
      _plateController.text = vehicle.plateNumber ?? '';
      _odometerController.text = AppFormatters.formatInteger(
        vehicle.initialOdometer,
      );
      if (vehicle.tankCapacity case final capacity?) {
        _tankController.text = AppFormatters.formatDecimalInput(capacity);
      }
      _selectedType = vehicle.type;
      _selectedFuelType = vehicle.fuelType;
    }
    _initialValues = _formValues;
    _initialTankText = _tankController.text;
  }

  Future<void> _confirmDiscard() async {
    if (_isSubmitting || _discardDialogOpen) return;
    _discardDialogOpen = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan kendaraan belum disimpan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Lanjut isi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    _discardDialogOpen = false;
    if (discard == true && mounted) context.pop();
  }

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
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    final editing = widget.editing;
    if (editing != null && _formValues == _initialValues) {
      context.pop();
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final odometer = AppFormatters.parseInteger(_odometerController.text)!;
      final tankCapacity = AppFormatters.parseDecimal(_tankController.text);

      if (editing != null) {
        await ref
            .read(vehicleRepositoryProvider)
            .updateVehicle(
              id: editing.id,
              name: _nameController.text,
              type: _selectedType,
              brand: _brandController.text,
              model: _modelController.text,
              plateNumber: _plateController.text,
              fuelType: _selectedFuelType,
              tankCapacity: _tankController.text == _initialTankText
                  ? editing.tankCapacity
                  : tankCapacity,
            );
        if (mounted) context.pop();
        return;
      }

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

      if (!mounted) return;
      if (widget.fromGarage) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(AppStrings.vehicleSavedMessage)),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          context.go(AppRoutes.garage);
        }
        return;
      }
      var message = AppStrings.vehicleSavedMessage;
      try {
        await ref
            .read(activeVehicleIdProvider.notifier)
            .setActiveVehicleId(vehicleId);
      } catch (_) {
        // Creation already committed. A preference failure must not prompt
        // another insert when the user retries vehicle selection.
        message =
            'Kendaraan tersimpan. Pilihan kendaraan aktif gagal disimpan.';
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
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

    return PopScope(
      canPop: !_isSubmitting && _formValues == _initialValues,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: Navigator.canPop(context)
              ? BackButton(
                  onPressed: () {
                    if (_isSubmitting) return;
                    if (_formValues == _initialValues) {
                      context.pop();
                    } else {
                      _confirmDiscard();
                    }
                  },
                )
              : null,
          title: Text(
            _isEditing ? 'Edit kendaraan' : AppStrings.vehicleSetupTitle,
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                child: Form(
                  key: _formKey,
                  onChanged: () => setState(() {}),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isEditing
                            ? 'Odometer hanya dapat berubah melalui catatan transaksi.'
                            : widget.fromGarage
                            ? 'Isi data kendaraan yang ingin ditambahkan.'
                            : AppStrings.vehicleSetupSubtitle,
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
                        onChanged: (type) =>
                            setState(() => _selectedType = type),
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
                        children:
                            [
                              ..._fuelOptions,
                              if (!_fuelOptions.contains(_selectedFuelType))
                                _selectedFuelType,
                            ].map((fuel) {
                              final selected = _selectedFuelType == fuel;
                              return ChoiceChip(
                                label: Text(fuel),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _selectedFuelType = fuel),
                                materialTapTargetSize:
                                    MaterialTapTargetSize.padded,
                                selectedColor:
                                    theme.colorScheme.primaryContainer,
                                labelStyle: theme.textTheme.labelLarge
                                    ?.copyWith(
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
                          readOnly: _isEditing,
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
                      if (widget.editing case final vehicle?) ...[
                        _LabeledField(
                          label: 'Odometer saat ini',
                          child: Text(
                            AppFormatters.formatOdometer(
                              vehicle.currentOdometer,
                            ),
                            style: AppTypography.tabular(
                              theme.textTheme.bodyLarge!,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ],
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
                              : Text(
                                  _isEditing
                                      ? 'Simpan perubahan'
                                      : AppStrings.vehicleSaveButton,
                                ),
                        ),
                      ),
                    ],
                  ),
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
