import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_spacing.dart';
import '../../../../core/utils/formatters.dart';
import '../../domain/activity_filter.dart';
import '../providers/activity_providers.dart';

/// Opens the modal bottom sheet for editing Activity date range and sort order.
///
/// Uses local draft state so dismissing or cancelling does not mutate active
/// providers until "Terapkan filter" is pressed.
Future<void> showActivityFilterSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const ActivityFilterSheet(),
  );
}

class ActivityFilterSheet extends ConsumerStatefulWidget {
  const ActivityFilterSheet({super.key});

  @override
  ConsumerState<ActivityFilterSheet> createState() =>
      _ActivityFilterSheetState();
}

class _ActivityFilterSheetState extends ConsumerState<ActivityFilterSheet> {
  late ActivityDatePreset _preset;
  late DateTime _customStart;
  late DateTime _customEnd;
  late ActivitySortOrder _sortOrder;
  bool _resetTypeOnApply = false;

  @override
  void initState() {
    super.initState();
    final currentRange = ref.read(activityDateRangeProvider);
    _preset = currentRange.preset;
    final now = DateTime.now();
    _customStart = currentRange.customStart ?? DateTime(now.year, now.month, 1);
    _customEnd =
        currentRange.customEnd ?? DateTime(now.year, now.month, now.day);
    _sortOrder = ref.read(activitySortOrderProvider);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _customStart : _customEnd;
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      locale: const Locale('id', 'ID'),
    );
    if (picked == null || !mounted) return;

    setState(() {
      if (isStart) {
        _customStart = picked;
        if (_customStart.isAfter(_customEnd)) {
          _customEnd = _customStart;
        }
      } else {
        _customEnd = picked;
        if (_customEnd.isBefore(_customStart)) {
          _customStart = _customEnd;
        }
      }
    });
  }

  void _resetDraft() {
    setState(() {
      _preset = ActivityDatePreset.currentMonth;
      _sortOrder = ActivitySortOrder.newestFirst;
      _resetTypeOnApply = true;
    });
  }

  void _apply() {
    final nextRange = switch (_preset) {
      ActivityDatePreset.currentMonth => const ActivityDateRange.currentMonth(),
      ActivityDatePreset.previousMonth =>
        const ActivityDateRange.previousMonth(),
      ActivityDatePreset.allDates => const ActivityDateRange.allDates(),
      ActivityDatePreset.custom => ActivityDateRange.custom(
        start: _customStart,
        end: _customEnd,
      ),
    };

    ref.read(activityDateRangeProvider.notifier).setRange(nextRange);
    ref.read(activitySortOrderProvider.notifier).setSortOrder(_sortOrder);
    if (_resetTypeOnApply) {
      ref
          .read(activityTypeFilterProvider.notifier)
          .setType(ActivityTypeFilter.all);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Filter & Urutkan',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton(
                  onPressed: _resetDraft,
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  child: const Text('Reset filter'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Periode', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _FilterChoiceChip(
                  label: 'Bulan ini',
                  selected: _preset == ActivityDatePreset.currentMonth,
                  onSelected: () {
                    setState(() {
                      _preset = ActivityDatePreset.currentMonth;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
                _FilterChoiceChip(
                  label: 'Bulan lalu',
                  selected: _preset == ActivityDatePreset.previousMonth,
                  onSelected: () {
                    setState(() {
                      _preset = ActivityDatePreset.previousMonth;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
                _FilterChoiceChip(
                  label: 'Semua tanggal',
                  selected: _preset == ActivityDatePreset.allDates,
                  onSelected: () {
                    setState(() {
                      _preset = ActivityDatePreset.allDates;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
                _FilterChoiceChip(
                  label: 'Rentang custom',
                  selected: _preset == ActivityDatePreset.custom,
                  onSelected: () {
                    setState(() {
                      _preset = ActivityDatePreset.custom;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
              ],
            ),
            if (_preset == ActivityDatePreset.custom) ...[
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: true),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(LucideIcons.calendar, size: 16),
                      label: Text(
                        'Mulai: ${AppFormatters.formatDate(_customStart)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(isStart: false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(LucideIcons.calendar, size: 16),
                      label: Text(
                        'Akhir: ${AppFormatters.formatDate(_customEnd)}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            Text('Urutkan', style: theme.textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                _FilterChoiceChip(
                  label: 'Terbaru dahulu',
                  selected: _sortOrder == ActivitySortOrder.newestFirst,
                  onSelected: () {
                    setState(() {
                      _sortOrder = ActivitySortOrder.newestFirst;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
                _FilterChoiceChip(
                  label: 'Terlama dahulu',
                  selected: _sortOrder == ActivitySortOrder.oldestFirst,
                  onSelected: () {
                    setState(() {
                      _sortOrder = ActivitySortOrder.oldestFirst;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
                _FilterChoiceChip(
                  label: 'Biaya tertinggi',
                  selected: _sortOrder == ActivitySortOrder.highestCost,
                  onSelected: () {
                    setState(() {
                      _sortOrder = ActivitySortOrder.highestCost;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
                _FilterChoiceChip(
                  label: 'Biaya terendah',
                  selected: _sortOrder == ActivitySortOrder.lowestCost,
                  onSelected: () {
                    setState(() {
                      _sortOrder = ActivitySortOrder.lowestCost;
                      _resetTypeOnApply = false;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    child: const Text('Batal'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton(
                    onPressed: _apply,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Terapkan filter'),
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

class _FilterChoiceChip extends StatelessWidget {
  const _FilterChoiceChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      materialTapTargetSize: MaterialTapTargetSize.padded,
    );
  }
}
