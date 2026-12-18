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
import '../../reminders/presentation/providers/reminder_providers.dart';
import '../domain/service_presets.dart';
import 'providers/service_log_providers.dart';

/// Full-featured Add / Edit Service Log screen (Phase 2C.3 / 2D.3).
class AddServiceScreen extends ConsumerStatefulWidget {
  const AddServiceScreen({super.key, this.initialLog, this.completingReminder})
    : assert(initialLog == null || completingReminder == null);

  final Reminder? completingReminder;

  final ServiceLog? initialLog;

  @override
  ConsumerState<AddServiceScreen> createState() => _AddServiceScreenState();
}

class _AddServiceScreenState extends ConsumerState<AddServiceScreen> {
  final _formKey = GlobalKey<FormState>();
  final _costController = TextEditingController();
  final _titleController = TextEditingController();
  final _odometerController = TextEditingController();
  final _workshopController = TextEditingController();
  final _notesController = TextEditingController();

  int? _lockedVehicleId;
  bool _initializedForVehicle = false;
  bool _isProgrammaticUpdate = false;
  bool _isDirty = false;
  bool _isSaving = false;
  bool _isTitleCustomized = false;
  bool _showAllCategories = false;

  late ServicePresetOption _selectedPreset;
  DateTime _loggedAt = DateTime.now();
  String? _submitError;

  bool get _isEditMode => widget.initialLog != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLog;
    if (initial != null) {
      _lockedVehicleId = initial.vehicleId;
      _selectedPreset = ServicePresets.customOption;
      _initializeFromExistingLog(initial);
    } else {
      final reminder = widget.completingReminder;
      final activeVehicle = reminder == null
          ? ref.read(activeVehicleProvider)
          : null;
      _lockedVehicleId = reminder?.vehicleId ?? activeVehicle?.id;

      if (activeVehicle != null) {
        _initializeFromVehicle(activeVehicle);
      } else {
        _selectedPreset = ServicePresets.customOption;
      }
    }

    _costController.addListener(_onFieldChanged);
    _titleController.addListener(_onTitleChanged);
    _odometerController.addListener(_onFieldChanged);
    _workshopController.addListener(_onFieldChanged);
    _notesController.addListener(_onFieldChanged);
  }

  void _initializeFromExistingLog(ServiceLog log) {
    _isProgrammaticUpdate = true;
    _costController.text = AppFormatters.formatCurrencyCompact(log.totalCost);
    _titleController.text = log.title;
    _odometerController.text = AppFormatters.formatInteger(log.odometer);
    _workshopController.text = log.workshopName ?? '';
    _notesController.text = log.notes ?? '';
    _loggedAt = log.loggedAt;
    _isTitleCustomized = true;
    _isProgrammaticUpdate = false;
  }

  void _initializeFromVehicle(Vehicle vehicle) {
    if (_initializedForVehicle) return;
    _initializedForVehicle = true;
    _isProgrammaticUpdate = true;

    final primary = ServicePresets.primaryFor(vehicle.type);
    final additional = ServicePresets.additionalFor(vehicle.type);
    final existing = widget.initialLog;

    if (existing != null) {
      final all = [...primary, ...additional];
      ServicePresetOption? matchedByTitle;
      ServicePresetOption? matchedByCategory;
      for (final p in all) {
        if (p.category == existing.category &&
            p.label.toLowerCase() == existing.title.trim().toLowerCase()) {
          matchedByTitle = p;
          break;
        }
        matchedByCategory ??= p.category == existing.category ? p : null;
      }
      final chosen =
          matchedByTitle ?? matchedByCategory ?? ServicePresets.customOption;
      _selectedPreset = chosen;
      if (additional.contains(chosen)) {
        _showAllCategories = true;
      }
    } else {
      final reminder = widget.completingReminder;
      _selectedPreset = reminder == null
          ? primary.first
          : [...primary, ...additional]
                    .where((preset) => preset.label == reminder.title)
                    .firstOrNull ??
                ServicePresets.customOption;
      _showAllCategories = additional.contains(_selectedPreset);
      _titleController.text = reminder?.title ?? _selectedPreset.label;
      _isTitleCustomized = reminder != null;
      _odometerController.text = AppFormatters.formatInteger(
        vehicle.currentOdometer,
      );
    }

    _isProgrammaticUpdate = false;
  }

  @override
  void dispose() {
    _costController.dispose();
    _titleController.dispose();
    _odometerController.dispose();
    _workshopController.dispose();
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

  void _onTitleChanged() {
    if (_isProgrammaticUpdate) return;
    setState(() {
      _isTitleCustomized = true;
      _isDirty = true;
      _submitError = null;
    });
  }

  void _selectPreset(ServicePresetOption preset) {
    _isProgrammaticUpdate = true;
    if (!_isTitleCustomized || _titleController.text.trim().isEmpty) {
      _titleController.text = preset.isCustom ? '' : preset.label;
    }
    _isProgrammaticUpdate = false;

    setState(() {
      _selectedPreset = preset;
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
          'Perubahan catatan servis yang belum disimpan akan hilang.',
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
    if (_isSaving) return;
    final canLeave = await _confirmDiscardChanges();
    if (canLeave && mounted) {
      context.pop();
    }
  }

  Future<void> _submit(Vehicle vehicle) async {
    if (_isSaving) return;
    setState(() => _submitError = null);

    if (!_formKey.currentState!.validate()) return;

    final parsedCost = AppFormatters.parseCurrency(_costController.text)
        ?.toDouble();
    if (parsedCost == null || !parsedCost.isFinite || parsedCost < 0) {
      setState(() {
        _submitError = 'Masukkan total biaya yang valid (Rp0 jika gratis).';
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
          parsedCost: parsedCost,
          odometer: odometer,
        )) {
      _isDirty = false;
      context.pop(false);
      return;
    }

    setState(() => _isSaving = true);

    try {
      if (existing != null) {
        final updated = await ref
            .read(serviceLogRepositoryProvider)
            .updateServiceLog(
              id: existing.id,
              vehicleId: vehicle.id,
              loggedAt: _loggedAt,
              odometer: odometer,
              category: _selectedPreset.category,
              title: _titleController.text,
              totalCost: parsedCost,
              workshopName: _workshopController.text,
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
          const SnackBar(content: Text('Perubahan catatan servis disimpan.')),
        );
        context.pop(true);
        return;
      }

      final reminder = widget.completingReminder;
      if (reminder != null) {
        await ref
            .read(reminderRepositoryProvider)
            .recordServiceAndComplete(
              expected: reminder,
              loggedAt: _loggedAt,
              odometer: odometer,
              category: _selectedPreset.category,
              title: _titleController.text,
              totalCost: parsedCost,
              workshopName: _workshopController.text,
              notes: _notesController.text,
            );
      } else {
        await ref
            .read(serviceLogRepositoryProvider)
            .createServiceLog(
              vehicleId: vehicle.id,
              loggedAt: _loggedAt,
              odometer: odometer,
              category: _selectedPreset.category,
              title: _titleController.text,
              totalCost: parsedCost,
              workshopName: _workshopController.text,
              notes: _notesController.text,
            );
      }

      if (!mounted) return;
      _isDirty = false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reminder == null
                ? 'Catatan servis berhasil disimpan.'
                : 'Servis dan penyelesaian pengingat disimpan.',
          ),
        ),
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
        _submitError = 'Gagal menyimpan catatan servis. Silakan coba lagi.';
      });
    }
  }

  bool _hasActualChanges({
    required ServiceLog existing,
    required double parsedCost,
    required int odometer,
  }) {
    String? norm(String? s) {
      final t = s?.trim();
      return t == null || t.isEmpty ? null : t;
    }

    return odometer != existing.odometer ||
        _loggedAt != existing.loggedAt ||
        _selectedPreset.category != existing.category ||
        _titleController.text.trim() != existing.title.trim() ||
        (parsedCost - existing.totalCost).abs() > 0.0001 ||
        norm(_workshopController.text) != norm(existing.workshopName) ||
        norm(_notesController.text) != norm(existing.notes);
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
      canPop: !_isDirty && !_isSaving,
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
              Text(_isEditMode ? 'Edit Servis' : 'Catat Servis'),
              Text(
                widget.completingReminder == null
                    ? 'Servis dan perawatan kendaraan'
                    : 'Selesaikan pengingat',
                style: theme.textTheme.bodyMedium,
              ),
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
    final parsedCost = AppFormatters.parseCurrency(_costController.text);
    final primaryCategories = ServicePresets.primaryFor(vehicle.type);
    final additionalCategories = ServicePresets.additionalFor(vehicle.type);
    final visibleCategories = _showAllCategories
        ? [...primaryCategories, ...additionalCategories]
        : primaryCategories;

    final brandModel = [
      if (vehicle.brand != null && vehicle.brand!.trim().isNotEmpty)
        vehicle.brand!.trim(),
      if (vehicle.model != null && vehicle.model!.trim().isNotEmpty)
        vehicle.model!.trim(),
    ].join(' ');

    final summaryTitle = _titleController.text.trim().isNotEmpty
        ? _titleController.text.trim()
        : _selectedPreset.label;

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
            // B. Active Vehicle Card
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

            // C. Service Cost (Main Focal Point)
            Text('Total Biaya Servis', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('service_cost_field'),
              controller: _costController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: const [IndonesianCurrencyInputFormatter()],
              style: AppTypography.tabular(theme.textTheme.headlineMedium!),
              decoration: const InputDecoration(
                hintText: 'Rp150.000',
                helperText: 'Masukkan Rp0 untuk servis gratis atau garansi.',
              ),
              validator: (value) {
                final raw = value?.trim() ?? '';
                if (raw.isEmpty) {
                  return 'Biaya servis wajib diisi (masukkan Rp0 jika gratis)';
                }
                final parsed = AppFormatters.parseCurrency(raw)?.toDouble();
                return AppValidators.validateNonNegativeDouble(
                  parsed,
                  'Total biaya',
                );
              },
            ),
            const SizedBox(height: AppSpacing.xl),

            // D. Service Category
            Text('Kategori Perawatan', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 420 ? 3 : 2;
                final rows = <Widget>[];
                for (var i = 0; i < visibleCategories.length; i += cols) {
                  final rowItems = visibleCategories.sublist(
                    i,
                    (i + cols).clamp(0, visibleCategories.length),
                  );
                  rows.add(
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var c = 0; c < cols; c++) ...[
                            if (c > 0) const SizedBox(width: AppSpacing.sm),
                            if (c < rowItems.length)
                              Expanded(
                                child: _CategoryCard(
                                  option: rowItems[c],
                                  selected:
                                      _selectedPreset.id == rowItems[c].id,
                                  onTap: () => _selectPreset(rowItems[c]),
                                ),
                              )
                            else
                              const Expanded(child: SizedBox.shrink()),
                          ],
                        ],
                      ),
                    ),
                  );
                  if (i + cols < visibleCategories.length) {
                    rows.add(const SizedBox(height: AppSpacing.sm));
                  }
                }
                return Column(children: rows);
              },
            ),
            if (additionalCategories.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () =>
                      setState(() => _showAllCategories = !_showAllCategories),
                  icon: Icon(
                    _showAllCategories
                        ? LucideIcons.chevronUp
                        : LucideIcons.chevronDown,
                    size: 16,
                  ),
                  label: Text(
                    _showAllCategories
                        ? 'Sembunyikan kategori lainnya'
                        : 'Lihat kategori lainnya (${additionalCategories.length})',
                  ),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),

            // E. Service Title
            Text('Nama Perawatan', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('service_title_field'),
              controller: _titleController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _selectedPreset.isCustom
                    ? 'Contoh: Penggantian seal shock depan'
                    : _selectedPreset.label,
              ),
              validator: (value) =>
                  AppValidators.validateRequiredText(value, 'Nama perawatan'),
            ),
            const SizedBox(height: AppSpacing.xl),

            // F. Service Details
            Text(
              'Odometer Saat Servis (km)',
              style: theme.textTheme.labelLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('service_odometer_field'),
              controller: _odometerController,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: const [IndonesianIntegerInputFormatter()],
              style: AppTypography.tabular(theme.textTheme.bodyLarge!),
              decoration: const InputDecoration(
                hintText: '52.250',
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
            const SizedBox(height: AppSpacing.xl),

            // G. Optional Information
            Text('Nama Bengkel (opsional)', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('service_workshop_field'),
              controller: _workshopController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Contoh: Bengkel Resmi Honda / AHASS',
              ),
            ),
            const SizedBox(height: AppSpacing.lg),

            Text('Catatan (opsional)', style: theme.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.sm),
            TextFormField(
              key: const ValueKey('service_notes_field'),
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Detail suku cadang atau keluhan kendaraan',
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
                          'Total Biaya Perawatan',
                          style: theme.textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          parsedCost != null
                              ? AppFormatters.formatCurrencyCompact(parsedCost)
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
                          'Perawatan',
                          style: theme.textTheme.bodyMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: Text(
                          summaryTitle,
                          style: theme.textTheme.titleMedium,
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
                                  : 'Simpan Servis',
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

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.option,
    required this.selected,
    required this.onTap,
  });

  final ServicePresetOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      button: true,
      selected: selected,
      label: option.label,
      child: Material(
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
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Icon(
                    option.icon,
                    size: 18,
                    color: selected
                        ? theme.colorScheme.onPrimaryContainer
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      option.label,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: selected
                            ? theme.colorScheme.onPrimaryContainer
                            : theme.colorScheme.onSurface,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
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
