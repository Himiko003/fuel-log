import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../app/theme/app_typography.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/odometer_consistency_service.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/numeric_input_formatters.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../dashboard/presentation/widgets/vehicle_silhouette.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';
import '../domain/fuel_calculator.dart';
import 'providers/fuel_log_providers.dart';

enum _FuelInputMode { nominal, liter }

/// Full-featured Add / Edit Fuel Log screen (Phase 2C.2 / 2D.3).
class AddFuelScreen extends ConsumerStatefulWidget {
  const AddFuelScreen({super.key, this.initialLog});

  final FuelLog? initialLog;

  @override
  ConsumerState<AddFuelScreen> createState() => _AddFuelScreenState();
}

class _AddFuelScreenState extends ConsumerState<AddFuelScreen> {
  static const List<String> _fuelPresets = [
    'Pertalite',
    'Pertamax',
    'Pertamax Turbo',
    'Solar',
    'Dexlite',
    'Pertamina Dex',
    'Lainnya',
  ];

  final _formKey = GlobalKey<FormState>();
  final _costController = TextEditingController();
  final _priceController = TextEditingController();
  final _volumeController = TextEditingController();
  final _customFuelController = TextEditingController();
  final _odometerController = TextEditingController();
  final _stationController = TextEditingController();
  final _notesController = TextEditingController();

  int? _lockedVehicleId;
  bool _initializedForVehicle = false;
  bool _isProgrammaticUpdate = false;
  bool _isDirty = false;
  bool _isAwaitingConfirmation = false;
  bool _isSaving = false;

  _FuelInputMode _inputMode = _FuelInputMode.nominal;
  bool _useReceiptExact = false;
  String _selectedFuelChip = 'Pertamax';
  DateTime _loggedAt = DateTime.now();
  bool _isFullTank = false;
  double? _suggestedPricePerLiter;
  String? _submitError;

  bool get _isEditMode => widget.initialLog != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLog;
    if (initial != null) {
      _lockedVehicleId = initial.vehicleId;
      _initializeFromExistingLog(initial);
    } else {
      final activeVehicle = ref.read(activeVehicleProvider);
      _lockedVehicleId = activeVehicle?.id;
      if (activeVehicle != null) {
        _initializeFromVehicle(activeVehicle);
      }
    }

    _costController.addListener(_onFieldChanged);
    _priceController.addListener(_onFieldChanged);
    _volumeController.addListener(_onFieldChanged);
    _customFuelController.addListener(_onFuelOrFieldChanged);
    _odometerController.addListener(_onFieldChanged);
    _stationController.addListener(_onFieldChanged);
    _notesController.addListener(_onFieldChanged);
  }

  void _initializeFromExistingLog(FuelLog log) {
    _initializedForVehicle = true;
    _isProgrammaticUpdate = true;

    // Preserve exact stored receipt values without silent recalculation.
    _useReceiptExact = true;
    _costController.text = AppFormatters.formatCurrencyCompact(log.totalCost);
    _priceController.text = AppFormatters.formatCurrencyCompact(
      log.pricePerLiter,
    );
    _volumeController.text = AppFormatters.formatDecimalInput(log.volumeLiters);
    _odometerController.text = AppFormatters.formatInteger(log.odometer);
    _loggedAt = log.loggedAt;
    _isFullTank = log.isFullTank;
    _stationController.text = log.stationName ?? '';
    _notesController.text = log.notes ?? '';

    final storedFuel = log.fuelType?.trim();
    if (storedFuel == null || storedFuel.isEmpty) {
      // Preserve legacy nullable fuelType unless user explicitly selects one.
      _selectedFuelChip = '';
    } else if (_fuelPresets.contains(storedFuel) && storedFuel != 'Lainnya') {
      _selectedFuelChip = storedFuel;
    } else {
      _selectedFuelChip = 'Lainnya';
      _customFuelController.text = storedFuel;
    }

    _isProgrammaticUpdate = false;
  }

  void _initializeFromVehicle(Vehicle vehicle) {
    if (_initializedForVehicle) return;
    _initializedForVehicle = true;
    _isProgrammaticUpdate = true;

    _odometerController.text = AppFormatters.formatInteger(
      vehicle.currentOdometer,
    );

    if (_fuelPresets.contains(vehicle.fuelType) &&
        vehicle.fuelType != 'Lainnya') {
      _selectedFuelChip = vehicle.fuelType;
    } else {
      _selectedFuelChip = 'Lainnya';
      _customFuelController.text = vehicle.fuelType;
    }

    _isProgrammaticUpdate = false;
    _loadSuggestedPrice(vehicle.id, _effectiveFuelType);
  }

  @override
  void dispose() {
    _costController.dispose();
    _priceController.dispose();
    _volumeController.dispose();
    _customFuelController.dispose();
    _odometerController.dispose();
    _stationController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (_isProgrammaticUpdate) return;
    setState(() {
      _isDirty = true;
      _submitError = null;
    });
  }

  void _onFuelOrFieldChanged() {
    if (_isProgrammaticUpdate) return;
    setState(() {
      _isDirty = true;
      _submitError = null;
    });
    final vehicleId = _lockedVehicleId;
    if (vehicleId != null && _selectedFuelChip == 'Lainnya') {
      _loadSuggestedPrice(vehicleId, _effectiveFuelType);
    }
  }

  String get _effectiveFuelType {
    if (_selectedFuelChip == 'Lainnya') {
      return _customFuelController.text.trim();
    }
    return _selectedFuelChip;
  }

  Future<void> _loadSuggestedPrice(int vehicleId, String fuelType) async {
    if (_isEditMode) return;
    if (fuelType.trim().isEmpty) {
      if (mounted) setState(() => _suggestedPricePerLiter = null);
      return;
    }

    final price = await ref
        .read(fuelLogRepositoryProvider)
        .getLatestPricePerLiter(vehicleId: vehicleId, fuelType: fuelType);

    if (!mounted) return;
    if (_effectiveFuelType == fuelType) {
      setState(() => _suggestedPricePerLiter = price);
    }
  }

  FuelCalculationResult? _computeCurrentCalculation() {
    final price = AppFormatters.parseCurrency(_priceController.text)
        ?.toDouble();
    if (price == null || price <= 0) return null;

    if (_useReceiptExact) {
      final cost = AppFormatters.parseCurrency(_costController.text)
          ?.toDouble();
      final volume = AppFormatters.parseDecimal(_volumeController.text);
      if (cost == null || cost <= 0 || volume == null || volume <= 0) {
        return null;
      }
      try {
        return FuelCalculator.fromReceipt(
          totalCost: cost,
          pricePerLiter: price,
          volumeLiters: volume,
        );
      } catch (_) {
        return null;
      }
    }

    if (_inputMode == _FuelInputMode.nominal) {
      final cost = AppFormatters.parseCurrency(_costController.text)
          ?.toDouble();
      if (cost == null || cost <= 0) return null;
      try {
        return FuelCalculator.calculateFromCost(
          totalCost: cost,
          pricePerLiter: price,
        );
      } catch (_) {
        return null;
      }
    } else {
      final volume = AppFormatters.parseDecimal(_volumeController.text);
      if (volume == null || volume <= 0) return null;
      try {
        return FuelCalculator.calculateFromVolume(
          volumeLiters: volume,
          pricePerLiter: price,
        );
      } catch (_) {
        return null;
      }
    }
  }

  double? _receiptRoundingDifference(FuelCalculationResult? calc) {
    if (!_useReceiptExact || calc == null) return null;
    final expectedTotal = (calc.volumeLiters * calc.pricePerLiter)
        .roundToDouble();
    final diff = (calc.totalCost - expectedTotal).abs();
    return diff >= 1 ? diff : null;
  }

  void _switchMode(_FuelInputMode targetMode) {
    if (_inputMode == targetMode) return;
    final currentCalc = _computeCurrentCalculation();

    _isProgrammaticUpdate = true;
    if (targetMode == _FuelInputMode.liter && currentCalc != null) {
      _volumeController.text = AppFormatters.formatDecimalInput(
        currentCalc.volumeLiters,
      );
    } else if (targetMode == _FuelInputMode.nominal && currentCalc != null) {
      _costController.text = AppFormatters.formatCurrencyCompact(
        currentCalc.totalCost,
      );
    }
    _isProgrammaticUpdate = false;

    setState(() {
      _inputMode = targetMode;
      _submitError = null;
    });
  }

  void _toggleReceiptExact(bool enabled) {
    final currentCalc = _computeCurrentCalculation();

    _isProgrammaticUpdate = true;
    if (enabled && currentCalc != null) {
      if (_costController.text.trim().isEmpty) {
        _costController.text = AppFormatters.formatCurrencyCompact(
          currentCalc.totalCost,
        );
      }
      if (_volumeController.text.trim().isEmpty) {
        _volumeController.text = AppFormatters.formatDecimalInput(
          currentCalc.volumeLiters,
        );
      }
    }
    _isProgrammaticUpdate = false;

    setState(() {
      _useReceiptExact = enabled;
      _isDirty = true;
      _submitError = null;
    });
  }

  void _applySuggestedPrice(double price) {
    _isProgrammaticUpdate = true;
    _priceController.text = AppFormatters.formatCurrencyCompact(price);
    _isProgrammaticUpdate = false;
    setState(() {
      _isDirty = true;
      _submitError = null;
    });
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _loggedAt,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 1, 12, 31),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _loggedAt = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _loggedAt.hour,
        _loggedAt.minute,
      );
      _isDirty = true;
      _submitError = null;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_loggedAt),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _loggedAt = DateTime(
        _loggedAt.year,
        _loggedAt.month,
        _loggedAt.day,
        picked.hour,
        picked.minute,
      );
      _isDirty = true;
      _submitError = null;
    });
  }

  Future<bool> _confirmDiscardChanges() async {
    if (!_isDirty || _isSaving) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Batalkan pencatatan?'),
        content: const Text(
          'Perubahan pengisian BBM yang belum disimpan akan hilang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Lanjut Isi'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _handleBackPressed() async {
    final canLeave = await _confirmDiscardChanges();
    if (canLeave && mounted) {
      context.pop();
    }
  }

  Future<void> _submit(Vehicle vehicle) async {
    if (_isSaving || _isAwaitingConfirmation) return;
    setState(() => _submitError = null);

    if (!_formKey.currentState!.validate()) return;

    final calc = _computeCurrentCalculation();
    if (calc == null) {
      setState(() {
        _submitError = 'Lengkapi harga dan nominal atau volume yang valid.';
      });
      return;
    }

    final odometer = AppFormatters.parseInteger(_odometerController.text);
    if (odometer == null || odometer < 0) {
      setState(() {
        _submitError = 'Odometer tidak boleh negatif.';
      });
      return;
    }

    final existing = widget.initialLog;
    if (existing != null &&
        !_hasActualChanges(
          existing: existing,
          calc: calc,
          odometer: odometer,
        )) {
      _isDirty = false;
      context.pop(false);
      return;
    }

    if (vehicle.tankCapacity != null &&
        calc.volumeLiters > vehicle.tankCapacity!) {
      _isAwaitingConfirmation = true;
      bool? proceed;
      try {
        proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Volume melebihi kapasitas tangki'),
            content: Text(
              'Volume pengisian (${AppFormatters.formatVolumePrecise(calc.volumeLiters)}) '
              'melebihi kapasitas tangki kendaraan (${AppFormatters.formatVolumePrecise(vehicle.tankCapacity!)}). '
              'Tetap simpan catatan ini?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Periksa Lagi'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('Tetap Simpan'),
              ),
            ],
          ),
        );
      } finally {
        _isAwaitingConfirmation = false;
      }
      if (proceed != true || !mounted) {
        return;
      }
    }

    setState(() => _isSaving = true);

    try {
      final existing = widget.initialLog;
      if (existing != null) {
        final fuelValue = _effectiveFuelType.trim().isEmpty
            ? null
            : _effectiveFuelType.trim();
        final updated = await ref
            .read(fuelLogRepositoryProvider)
            .updateFuelLog(
              id: existing.id,
              vehicleId: vehicle.id,
              loggedAt: _loggedAt,
              odometer: odometer,
              totalCost: calc.totalCost,
              pricePerLiter: calc.pricePerLiter,
              volumeLiters: calc.volumeLiters,
              isFullTank: _isFullTank,
              fuelType: fuelValue,
              stationName: _stationController.text,
              notes: _notesController.text,
            );
        if (!mounted) return;
        if (!updated) {
          setState(() {
            _isSaving = false;
            _submitError = 'Transaksi ini sudah dihapus atau tidak ditemukan.';
          });
          return;
        }
        _isDirty = false;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Perubahan pengisian BBM disimpan.')),
        );
        context.pop(true);
        return;
      }

      await ref
          .read(fuelLogRepositoryProvider)
          .createFuelLog(
            vehicleId: vehicle.id,
            loggedAt: _loggedAt,
            odometer: odometer,
            totalCost: calc.totalCost,
            pricePerLiter: calc.pricePerLiter,
            volumeLiters: calc.volumeLiters,
            isFullTank: _isFullTank,
            fuelType: _effectiveFuelType,
            stationName: _stationController.text,
            notes: _notesController.text,
          );

      if (!mounted) return;
      _isDirty = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengisian BBM berhasil disimpan.')),
      );
      context.pop(true);
    } on OdometerConsistencyException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _submitError = e.message;
      });
    } on ArgumentError catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _submitError = e.message?.toString() ?? 'Input tidak valid.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _submitError = 'Gagal menyimpan pengisian BBM. Silakan coba lagi.';
      });
    }
  }

  bool _hasActualChanges({
    required FuelLog existing,
    required FuelCalculationResult calc,
    required int odometer,
  }) {
    String? norm(String? s) {
      final t = s?.trim();
      return t == null || t.isEmpty ? null : t;
    }

    return odometer != existing.odometer ||
        _loggedAt != existing.loggedAt ||
        _isFullTank != existing.isFullTank ||
        norm(_effectiveFuelType) != norm(existing.fuelType) ||
        norm(_stationController.text) != norm(existing.stationName) ||
        norm(_notesController.text) != norm(existing.notes) ||
        (calc.totalCost - existing.totalCost).abs() > 0.0001 ||
        (calc.pricePerLiter - existing.pricePerLiter).abs() > 0.0001 ||
        (calc.volumeLiters - existing.volumeLiters).abs() > 0.0001;
  }

  Vehicle? _resolveLockedVehicle(List<Vehicle> vehicles) {
    if (_lockedVehicleId == null) return null;
    for (final v in vehicles) {
      if (v.id == _lockedVehicleId) return v;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vehiclesAsync = ref.watch(vehiclesStreamProvider);

    return PopScope(
      canPop: !_isDirty || _isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleBackPressed();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: _handleBackPressed,
            icon: const Icon(LucideIcons.arrowLeft, size: 22),
            tooltip: 'Kembali',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_isEditMode ? 'Edit Pengisian' : 'Catat BBM'),
              Text('Pengisian bahan bakar', style: theme.textTheme.bodyMedium),
            ],
          ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: vehiclesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: EmptyStateView(
                    icon: LucideIcons.circleAlert,
                    title: 'Gagal memuat kendaraan',
                    description: 'Data kendaraan tidak dapat dimuat saat ini.',
                    actionLabel: 'Kembali',
                    onAction: () => context.pop(),
                  ),
                ),
                data: (vehicles) {
                  final vehicle = _resolveLockedVehicle(vehicles);
                  if (vehicle == null) {
                    return Padding(
                      padding: const EdgeInsets.all(AppSpacing.lg),
                      child: EmptyStateView(
                        icon: LucideIcons.car,
                        title: 'Kendaraan tidak tersedia',
                        description: 'Kendaraan yang dipilih sudah dihapus atau belum tersedia.',
                        actionLabel: 'Kembali',
                        onAction: () => context.pop(),
                      ),
                    );
                  }

                  if (!_initializedForVehicle) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted) {
                        setState(() => _initializeFromVehicle(vehicle));
                      }
                    });
                  }

                  return _buildForm(context, vehicle);
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForm(BuildContext context, Vehicle vehicle) {
    final theme = Theme.of(context);
    final calc = _computeCurrentCalculation();
    final roundingDiff = _receiptRoundingDifference(calc);

    final brandModel = [
      if (vehicle.brand != null && vehicle.brand!.trim().isNotEmpty)
        vehicle.brand!.trim(),
      if (vehicle.model != null && vehicle.model!.trim().isNotEmpty)
        vehicle.model!.trim(),
    ].join(' ');

    return Form(
      key: _formKey,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // B. Compact Active Vehicle Card
            AppCard(
              backgroundColor: AppColors.deepForest,
              borderColor: AppColors.primary.withValues(alpha: 0.4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          vehicle.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: AppColors.darkTextPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (brandModel.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            brandModel,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.darkTextSecondary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Odometer terkini: ${AppFormatters.formatOdometer(vehicle.currentOdometer)}',
                          style: AppTypography.tabular(
                            theme.textTheme.labelSmall!.copyWith(
                              color: AppColors.mint,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  VehicleSilhouette(type: vehicle.type, size: 56),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // C. Input Mode Segmented Selector
            Text('Mode Input', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _ModeButton(
                    label: 'Nominal',
                    selected: _inputMode == _FuelInputMode.nominal,
                    onTap: () => _switchMode(_FuelInputMode.nominal),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _ModeButton(
                    label: 'Liter',
                    selected: _inputMode == _FuelInputMode.liter,
                    onTap: () => _switchMode(_FuelInputMode.liter),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Sesuaikan nilai aktual struk',
                  style: theme.textTheme.bodyLarge,
                ),
                subtitle: Text(
                  'Isi total, harga/L, dan volume langsung dari struk SPBU.',
                  style: theme.textTheme.bodyMedium,
                ),
                value: _useReceiptExact,
                onChanged: _toggleReceiptExact,
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // D. Fuel Information
            Text('Jenis BBM', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: _fuelPresets.map((fuel) {
                final selected = _selectedFuelChip == fuel;
                return ChoiceChip(
                  label: Text(fuel),
                  selected: selected,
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
                  onSelected: (_) {
                    setState(() {
                      _selectedFuelChip = fuel;
                      _isDirty = true;
                      _submitError = null;
                    });
                    _loadSuggestedPrice(vehicle.id, _effectiveFuelType);
                  },
                );
              }).toList(),
            ),
            if (_selectedFuelChip == 'Lainnya') ...[
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _customFuelController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Jenis BBM',
                  hintText: 'Contoh: Shell Super',
                ),
                validator: (value) =>
                    AppValidators.validateRequiredText(value, 'Jenis BBM'),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),

            if (_useReceiptExact || _inputMode == _FuelInputMode.nominal) ...[
              _FieldLabel(
                label: 'Total Pembayaran',
                helper: !_useReceiptExact ? 'Input utama' : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: const ValueKey('fuel_cost_field'),
                controller: _costController,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: const [IndonesianCurrencyInputFormatter()],
                style: AppTypography.tabular(theme.textTheme.headlineMedium!),
                decoration: const InputDecoration(hintText: 'Rp50.000'),
                validator: (value) {
                  final parsed = AppFormatters.parseCurrency(value)?.toDouble();
                  return AppValidators.validatePositiveDouble(
                    parsed,
                    'Total pembayaran',
                  );
                },
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            if (_useReceiptExact || _inputMode == _FuelInputMode.liter) ...[
              _FieldLabel(
                label: 'Volume Pengisian (Liter)',
                helper: !_useReceiptExact ? 'Input utama' : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                key: const ValueKey('fuel_volume_field'),
                controller: _volumeController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                inputFormatters: const [
                  IndonesianDecimalInputFormatter(maxDecimalDigits: 3),
                ],
                style: AppTypography.tabular(theme.textTheme.headlineMedium!),
                decoration: const InputDecoration(
                  hintText: '4,125',
                  suffixText: 'L',
                ),
                validator: (value) {
                  final parsed = AppFormatters.parseDecimal(value);
                  return AppValidators.validatePositiveDouble(
                    parsed,
                    'Volume BBM',
                  );
                },
              ),
              const SizedBox(height: AppSpacing.lg),
            ],

            const _FieldLabel(label: 'Harga per Liter'),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('fuel_price_field'),
              controller: _priceController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: const [IndonesianCurrencyInputFormatter()],
              style: AppTypography.tabular(theme.textTheme.titleMedium!),
              decoration: const InputDecoration(hintText: 'Rp12.500'),
              validator: (value) {
                final parsed = AppFormatters.parseCurrency(value)?.toDouble();
                return AppValidators.validatePositiveDouble(
                  parsed,
                  'Harga per liter',
                );
              },
            ),
            if (_suggestedPricePerLiter != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionChip(
                  avatar: const Icon(LucideIcons.history, size: 16),
                  label: Text(
                    'Harga terakhir: ${AppFormatters.formatCurrencyCompact(_suggestedPricePerLiter!)}/L',
                  ),
                  onPressed: () =>
                      _applySuggestedPrice(_suggestedPricePerLiter!),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),

            // E. Fuel Calculation Summary
            AppCard(
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ringkasan Kalkulasi',
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryPair(
                          label:
                              _inputMode == _FuelInputMode.nominal &&
                                  !_useReceiptExact
                              ? 'Volume BBM (otomatis)'
                              : 'Volume BBM',
                          value: calc != null
                              ? AppFormatters.formatVolumePrecise(
                                  calc.volumeLiters,
                                )
                              : '-',
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: _SummaryPair(
                          label:
                              _inputMode == _FuelInputMode.liter &&
                                  !_useReceiptExact
                              ? 'Total Bayar (otomatis)'
                              : 'Total Pembayaran',
                          value: calc != null
                              ? AppFormatters.formatCurrencyCompact(
                                  calc.totalCost,
                                )
                              : '-',
                        ),
                      ),
                    ],
                  ),
                  if (roundingDiff != null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Selisih pembulatan struk ${AppFormatters.formatCurrencyCompact(roundingDiff)} dari perkalian volume x harga. Nilai aktual struk tetap dipertahankan.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // F. Transaction Details
            const _FieldLabel(label: 'Odometer Saat Ini (km)'),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('fuel_odometer_field'),
              controller: _odometerController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: const [IndonesianIntegerInputFormatter()],
              style: AppTypography.tabular(theme.textTheme.bodyLarge!),
              decoration: const InputDecoration(
                hintText: '52.150',
                suffixText: 'km',
              ),
              validator: (value) {
                final raw = value?.trim() ?? '';
                if (raw.isEmpty) return 'Odometer wajib diisi';
                final parsed = AppFormatters.parseInteger(raw);
                return AppValidators.validateNonNegativeInt(parsed, 'Odometer');
              },
            ),
            const SizedBox(height: AppSpacing.lg),

            Row(
              children: [
                Expanded(
                  child: _PickerTile(
                    icon: LucideIcons.calendar,
                    label: 'Tanggal',
                    value: AppFormatters.formatDate(_loggedAt),
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: _PickerTile(
                    icon: LucideIcons.clock,
                    label: 'Waktu',
                    value: AppFormatters.formatTime(_loggedAt),
                    onTap: _pickTime,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),

            AppCard(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: Text('Tangki Penuh', style: theme.textTheme.bodyLarge),
                subtitle: Text(
                  'Data tangki penuh membantu menghitung efisiensi BBM secara akurat.',
                  style: theme.textTheme.bodyMedium,
                ),
                value: _isFullTank,
                onChanged: (val) => setState(() {
                  _isFullTank = val;
                  _isDirty = true;
                }),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            // G. Optional Information
            const _FieldLabel(label: 'Lokasi / Nama SPBU (opsional)'),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              controller: _stationController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Contoh: Pertamina Jl. Sudirman',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            const _FieldLabel(label: 'Catatan (opsional)'),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('fuel_notes_field'),
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Catatan tambahan jika ada',
              ),
            ),
            const SizedBox(height: AppSpacing.xl),

            if (_submitError != null) ...[
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: AppColors.error),
                ),
                child: Row(
                  children: [
                    const Icon(
                      LucideIcons.circleAlert,
                      size: 18,
                      color: AppColors.error,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        _submitError!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            // H. Save Summary & Primary CTA
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Total Pembayaran',
                          style: theme.textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          calc != null
                              ? AppFormatters.formatCurrencyCompact(
                                  calc.totalCost,
                                )
                              : '-',
                          style: AppTypography.tabular(
                            theme.textTheme.titleMedium!.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Volume BBM',
                          style: theme.textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          calc != null
                              ? AppFormatters.formatVolumePrecise(
                                  calc.volumeLiters,
                                )
                              : '-',
                          style: AppTypography.tabular(
                            theme.textTheme.titleMedium!,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _isSaving ? null : () => _submit(vehicle),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 50),
                      ),
                      child: _isSaving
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
                                const Flexible(
                                  child: Text(
                                    'Menyimpan...',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            )
                          : Text(
                              _isEditMode
                                  ? 'Simpan Perubahan'
                                  : 'Simpan Pengisian',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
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

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: selected
          ? theme.colorScheme.primaryContainer
          : theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(
          color: selected
              ? theme.colorScheme.primary
              : theme.colorScheme.outline,
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: selected
                  ? theme.colorScheme.onPrimaryContainer
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, this.helper});

  final String label;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
        if (helper != null)
          Text(
            helper!,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
      ],
    );
  }
}

class _SummaryPair extends StatelessWidget {
  const _SummaryPair({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.tabular(theme.textTheme.titleLarge!),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(label, style: theme.textTheme.labelSmall),
                    Text(
                      value,
                      style: AppTypography.tabular(theme.textTheme.bodyLarge!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
