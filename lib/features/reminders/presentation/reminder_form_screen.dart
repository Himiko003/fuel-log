import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/tables/reminders_table.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/numeric_input_formatters.dart';
import '../../service_log/domain/service_presets.dart';
import '../domain/reminder_schedule.dart';
import 'providers/reminder_providers.dart';
import 'reminder_widgets.dart';

class ReminderFormScreen extends ConsumerWidget {
  const ReminderFormScreen({
    super.key,
    required this.vehicleId,
    this.reminderId,
    this.editing = false,
  });
  final int? vehicleId;
  final int? reminderId;
  final bool editing;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      title: Text(editing ? 'Edit Pengingat' : 'Tambah Pengingat'),
    ),
    body: ReminderScope(
      vehicleId: vehicleId,
      builder: (vehicle) {
        if (vehicle.isArchived) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Pulihkan kendaraan untuk mengelola pengingat.'),
            ),
          );
        }
        if (!editing) return _ReminderForm(vehicle: vehicle);
        final id = reminderId;
        if (id == null || id <= 0) {
          return const Center(child: Text('Alamat pengingat tidak valid.'));
        }
        final provider = reminderDetailProvider((
          vehicleId: vehicle.id,
          id: id,
        ));
        return reminderState(
          ref.watch(provider),
          retry: () => ref.invalidate(
            reminderRowProvider((vehicleId: vehicle.id, id: id)),
          ),
          data: (entry) {
            if (entry == null) {
              return const Center(child: Text('Pengingat tidak ditemukan.'));
            }
            if (entry.reminder.status == ReminderStatus.completed) {
              return const Center(child: Text('Pengingat ini sudah selesai.'));
            }
            return _ReminderForm(
              key: ValueKey(id),
              vehicle: vehicle,
              initial: entry.reminder,
            );
          },
        );
      },
    ),
  );
}

class _ReminderForm extends ConsumerStatefulWidget {
  const _ReminderForm({super.key, required this.vehicle, this.initial});
  final Vehicle vehicle;
  final Reminder? initial;

  @override
  ConsumerState<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends ConsumerState<_ReminderForm> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _notes = TextEditingController(text: widget.initial?.notes);
  late final _target = _numberController(widget.initial?.targetOdometer);
  late final _days = _numberController(widget.initial?.intervalDays);
  late final _kilometers = _numberController(widget.initial?.intervalKm);
  late var _mode = widget.initial?.triggerType ?? ReminderTriggerType.odometer;
  late var _date = widget.initial?.targetDate;
  late var _recurring =
      widget.initial?.intervalDays != null ||
      widget.initial?.intervalKm != null;
  bool _busy = false;
  bool _leaving = false;
  bool _confirming = false;
  String? _error;

  TextEditingController _numberController(int? value) => TextEditingController(
    text: value == null ? '' : AppFormatters.formatInteger(value),
  );
  bool get _hasDate => _mode != ReminderTriggerType.odometer;
  bool get _hasKm => _mode != ReminderTriggerType.date;

  ReminderSchedule get _schedule => ReminderSchedule(
    triggerType: _mode,
    targetDate: _hasDate ? _date : null,
    targetOdometer: _hasKm ? AppFormatters.parseInteger(_target.text) : null,
    intervalDays: _recurring && _hasDate
        ? AppFormatters.parseInteger(_days.text)
        : null,
    intervalKm: _recurring && _hasKm
        ? AppFormatters.parseInteger(_kilometers.text)
        : null,
  );

  bool get _dirty {
    final initial = widget.initial;
    final schedule = _schedule;
    if (initial == null) {
      return _title.text.trim().isNotEmpty ||
          _notes.text.trim().isNotEmpty ||
          _mode != ReminderTriggerType.odometer ||
          _recurring ||
          _date != null ||
          _target.text.isNotEmpty ||
          _days.text.isNotEmpty ||
          _kilometers.text.isNotEmpty;
    }
    return _title.text.trim() != initial.title ||
        _notes.text.trim() != (initial.notes ?? '') ||
        _mode != initial.triggerType ||
        schedule.localTargetDate !=
            ReminderSchedule.fromReminder(initial).localTargetDate ||
        schedule.targetOdometer != initial.targetOdometer ||
        schedule.intervalDays != initial.intervalDays ||
        schedule.intervalKm != initial.intervalKm ||
        _recurring !=
            (initial.intervalDays != null || initial.intervalKm != null);
  }

  @override
  void dispose() {
    for (final controller in [_title, _notes, _target, _days, _kilometers]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _leave() {
    _leaving = true;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(AppRoutes.reminders(widget.vehicle.id));
    }
  }

  Future<void> _requestExit() async {
    if (_busy || _confirming) return;
    if (!_dirty) {
      _leave();
      return;
    }
    _confirming = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Buang perubahan?'),
        content: const Text('Perubahan pengingat belum disimpan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Lanjut mengisi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (discard == true && mounted) _leave();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final initial = widget.initial;
    if (initial != null && !_dirty) {
      _leave();
      return;
    }
    final schedule = _schedule;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repository = ref.read(reminderRepositoryProvider);
      if (initial == null) {
        await repository.createReminder(
          vehicleId: widget.vehicle.id,
          title: _title.text,
          schedule: schedule,
          notes: _notes.text,
        );
      } else {
        final saved = await repository.updateReminder(
          vehicleId: widget.vehicle.id,
          id: initial.id,
          title: _title.text,
          schedule: schedule,
          notes: _notes.text,
          notificationsEnabled: initial.notificationsEnabled,
          expected: initial,
        );
        if (!saved) {
          if (mounted) {
            setState(
              () => _error =
                  'Pengingat sudah berubah. Buka ulang untuk mengedit.',
            );
          }
          return;
        }
      }
      if (mounted) _leave();
    } on ArgumentError catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Pengingat gagal disimpan. Coba lagi.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _number(
    TextEditingController controller,
    String label, {
    bool positive = false,
  }) => TextFormField(
    controller: controller,
    enabled: !_busy,
    keyboardType: TextInputType.number,
    inputFormatters: [const IndonesianIntegerInputFormatter()],
    decoration: InputDecoration(labelText: label),
    validator: (text) {
      final value = AppFormatters.parseInteger(text);
      return value == null || value < (positive ? 1 : 0)
          ? 'Masukkan $label yang valid.'
          : null;
    },
  );

  Future<void> _pickDate() async {
    final now = ref.read(reminderClockProvider)();
    final date = await showDatePicker(
      context: context,
      locale: const Locale('id', 'ID'),
      initialDate: _date ?? now,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _leaving,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _requestExit();
    },
    child: Form(
      key: _form,
      child: ReminderBody(
        children: [
          ReminderVehicleCard(vehicle: widget.vehicle),
          if (widget.initial == null)
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Contoh perawatan'),
              items: [
                for (final preset in {
                  ...ServicePresets.primaryFor(widget.vehicle.type),
                  ...ServicePresets.additionalFor(widget.vehicle.type),
                })
                  DropdownMenuItem(
                    value: preset.label,
                    child: Text(preset.label, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: _busy
                  ? null
                  : (value) {
                      if (value != null) _title.text = value;
                    },
            ),
          TextFormField(
            controller: _title,
            enabled: !_busy,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Nama pengingat'),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Isi nama pengingat.'
                : null,
          ),
          DropdownButtonFormField<ReminderTriggerType>(
            initialValue: _mode,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Pemicu'),
            items: [
              for (final mode in ReminderTriggerType.values)
                DropdownMenuItem(
                  value: mode,
                  child: Text(mode.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _mode = value);
                  },
          ),
          if (_mode == ReminderTriggerType.both)
            const Text(
              'Pengingat mengikuti target yang tercapai lebih dahulu.',
            ),
          if (_hasKm) _number(_target, 'Target odometer (km)'),
          if (_hasDate)
            FormField<DateTime>(
              key: ValueKey(_date),
              initialValue: _date,
              validator: (value) =>
                  value == null ? 'Pilih tanggal target.' : null,
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton(
                    onPressed: _busy ? null : _pickDate,
                    child: Text(
                      _date == null
                          ? 'Pilih tanggal target'
                          : 'Target · ${AppFormatters.formatDate(_date!)}',
                    ),
                  ),
                  if (field.errorText case final error?)
                    Text(
                      error,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ),
            ),
          DropdownButtonFormField<bool>(
            initialValue: _recurring,
            decoration: const InputDecoration(labelText: 'Pengulangan'),
            items: const [
              DropdownMenuItem(value: false, child: Text('Sekali saja')),
              DropdownMenuItem(value: true, child: Text('Berulang')),
            ],
            onChanged: _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _recurring = value);
                  },
          ),
          if (_recurring && _hasDate)
            _number(_days, 'Interval (hari)', positive: true),
          if (_recurring && _hasKm)
            _number(_kilometers, 'Interval (km)', positive: true),
          TextFormField(
            controller: _notes,
            enabled: !_busy,
            maxLines: 3,
            decoration: const InputDecoration(labelText: 'Catatan (opsional)'),
          ),
          if (_error case final error?)
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (_busy) const LinearProgressIndicator(),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('Simpan pengingat'),
          ),
          TextButton(
            onPressed: _busy ? null : _requestExit,
            child: const Text('Batal'),
          ),
        ],
      ),
    ),
  );
}
