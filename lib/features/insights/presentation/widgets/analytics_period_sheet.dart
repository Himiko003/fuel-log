import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/analytics_period.dart';

String analyticsPresetLabel(AnalyticsPreset preset) => switch (preset) {
  AnalyticsPreset.currentMonth => 'Bulan ini',
  AnalyticsPreset.previousMonth => 'Bulan lalu',
  AnalyticsPreset.last3Months => '3 bulan terakhir',
  AnalyticsPreset.last6Months => '6 bulan terakhir',
  AnalyticsPreset.last12Months => '12 bulan terakhir',
  AnalyticsPreset.allDates => 'Semua tanggal',
  AnalyticsPreset.custom => 'Rentang custom',
};

DateTime inclusiveEnd(CalendarWindow window) => DateTime(
  window.endExclusive.year,
  window.endExclusive.month,
  window.endExclusive.day - 1,
);

String analyticsWindowLabel(CalendarWindow? window) => window == null
    ? 'Belum ada tanggal transaksi'
    : '${AppFormatters.formatDate(window.start)} – ${AppFormatters.formatDate(inclusiveEnd(window))}';

Future<AnalyticsPeriod?> showAnalyticsPeriodSheet(
  BuildContext context,
  AnalyticsPeriod selected,
  DateTime reference,
) => showModalBottomSheet<AnalyticsPeriod>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) =>
      AnalyticsPeriodSheet(selected: selected, reference: reference),
);

class AnalyticsPeriodSheet extends StatefulWidget {
  const AnalyticsPeriodSheet({
    super.key,
    required this.selected,
    required this.reference,
  });
  final AnalyticsPeriod selected;
  final DateTime reference;

  @override
  State<AnalyticsPeriodSheet> createState() => _AnalyticsPeriodSheetState();
}

class _AnalyticsPeriodSheetState extends State<AnalyticsPeriodSheet> {
  late AnalyticsPreset _preset = widget.selected.preset;
  late DateTimeRange? _range = widget.selected.preset == AnalyticsPreset.custom
      ? DateTimeRange(
          start: widget.selected.resolve(widget.reference)!.start,
          end: inclusiveEnd(widget.selected.resolve(widget.reference)!),
        )
      : null;

  Future<void> _pickRange() async {
    final now = widget.reference;
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      locale: const Locale('id', 'ID'),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      currentDate: today,
      initialDateRange:
          _range ??
          DateTimeRange(start: DateTime(now.year, now.month), end: today),
      helpText: 'Pilih rentang tanggal',
      saveText: 'Simpan',
      cancelText: 'Batal',
    );
    if (!mounted || picked == null) return;
    setState(() {
      _range = picked;
      _preset = AnalyticsPreset.custom;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pilih periode', style: theme.textTheme.titleLarge),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final preset in AnalyticsPreset.values)
                  ChoiceChip(
                    label: Text(analyticsPresetLabel(preset)),
                    selected: _preset == preset,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _preset = preset),
                  ),
              ],
            ),
            if (_preset == AnalyticsPreset.custom) ...[
              const SizedBox(height: AppSpacing.md),
              OutlinedButton(
                key: const ValueKey('analytics_custom_range'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: _pickRange,
                child: Text(
                  _range == null
                      ? 'Pilih tanggal mulai dan akhir'
                      : '${AppFormatters.formatDate(_range!.start)} – ${AppFormatters.formatDate(_range!.end)}',
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed:
                        _preset == AnalyticsPreset.custom && _range == null
                        ? null
                        : () {
                            Navigator.pop(
                              context,
                              _preset == AnalyticsPreset.custom
                                  ? AnalyticsPeriod.custom(
                                      _range!.start,
                                      _range!.end,
                                    )
                                  : AnalyticsPeriod(_preset),
                            );
                          },
                    child: const Text('Terapkan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
