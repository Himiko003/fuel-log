import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/service_logs_table.dart';
import 'package:fuel_log/features/activity/domain/activity_filter.dart';
import 'package:fuel_log/features/activity/domain/activity_item.dart';
import 'package:fuel_log/features/activity/domain/activity_query.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  final now = DateTime(2026, 5, 15, 14, 0);

  FuelActivityItem makeFuel({
    required int id,
    int vehicleId = 1,
    required DateTime loggedAt,
    required int odometer,
    required double totalCost,
    String fuelType = 'Pertamax',
    String? stationName,
    String? notes,
  }) {
    return FuelActivityItem(
      FuelLog(
        id: id,
        vehicleId: vehicleId,
        loggedAt: loggedAt,
        odometer: odometer,
        volumeLiters: 4.0,
        pricePerLiter: totalCost / 4.0,
        totalCost: totalCost,
        isFullTank: true,
        fuelType: fuelType,
        stationName: stationName,
        notes: notes,
        createdAt: loggedAt,
        updatedAt: loggedAt,
      ),
    );
  }

  ServiceActivityItem makeService({
    required int id,
    int vehicleId = 1,
    required DateTime loggedAt,
    required int odometer,
    required double totalCost,
    ServiceCategory category = ServiceCategory.oil,
    String title = 'Ganti oli mesin',
    String? workshopName,
    String? notes,
  }) {
    return ServiceActivityItem(
      ServiceLog(
        id: id,
        vehicleId: vehicleId,
        loggedAt: loggedAt,
        odometer: odometer,
        category: category,
        title: title,
        totalCost: totalCost,
        workshopName: workshopName,
        notes: notes,
        createdAt: loggedAt,
        updatedAt: loggedAt,
      ),
    );
  }

  group('ActivityIdentity', () {
    test('distinguishes fuel:1 and service:1 and parses keys safely', () {
      const fuelId = ActivityIdentity(type: ActivityType.fuel, id: 1);
      const serviceId = ActivityIdentity(type: ActivityType.service, id: 1);

      expect(fuelId, isNot(equals(serviceId)));
      expect(fuelId.key, 'fuel:1');
      expect(serviceId.key, 'service:1');
      expect(ActivityIdentity.tryParse('fuel:1'), fuelId);
      expect(ActivityIdentity.tryParse('service:1'), serviceId);
      expect(ActivityIdentity.tryParse('invalid:1'), isNull);
      expect(ActivityIdentity.tryParse('fuel:0'), isNull);
      expect(ActivityIdentity.tryParse('fuel'), isNull);
    });
  });

  group('ActivityQueryProcessor filtering, search, sorting & grouping', () {
    final items = <ActivityItem>[
      makeFuel(
        id: 1,
        loggedAt: DateTime(2026, 5, 15, 9, 30), // Hari ini
        odometer: 10500,
        totalCost: 50000,
        fuelType: 'Pertamax',
        stationName: 'SPBU Pertamina Dago',
        notes: 'Isi sebelum touring',
      ),
      makeService(
        id: 1, // same numeric ID as fuel:1
        loggedAt: DateTime(2026, 5, 14, 16, 0), // Kemarin
        odometer: 10450,
        totalCost: 0, // Rp0 warranty
        category: ServiceCategory.other,
        title: 'Servis garansi berkala',
        workshopName: 'AHASS Merdeka',
        notes: 'Klaim garansi resmi',
      ),
      makeFuel(
        id: 2,
        loggedAt: DateTime(
          2026,
          4,
          30,
          23,
          59,
          59,
          999,
        ), // End of previous month
        odometer: 10200,
        totalCost: 120000,
        fuelType: 'Pertamax Turbo',
        stationName: 'Shell Pasteur',
      ),
      makeService(
        id: 2,
        loggedAt: DateTime(2026, 3, 10, 11, 0),
        odometer: 9800,
        totalCost: 250000,
        category: ServiceCategory.tire,
        title: 'Ganti ban belakang',
        workshopName: 'Planet Ban',
      ),
    ];

    test('filters by transaction type', () {
      final fuelOnly = ActivityQueryProcessor.applyFilter(
        items,
        const ActivityFilter(typeFilter: ActivityTypeFilter.fuelOnly),
        now: now,
      );
      expect(fuelOnly.length, 2);
      expect(fuelOnly.every((i) => i is FuelActivityItem), isTrue);

      final serviceOnly = ActivityQueryProcessor.applyFilter(
        items,
        const ActivityFilter(typeFilter: ActivityTypeFilter.serviceOnly),
        now: now,
      );
      expect(serviceOnly.length, 2);
      expect(serviceOnly.every((i) => i is ServiceActivityItem), isTrue);
    });

    test(
      'filters by currentMonth, previousMonth, and custom end-of-day range',
      () {
        final currentMonth = ActivityQueryProcessor.applyFilter(
          items,
          const ActivityFilter(dateRange: ActivityDateRange.currentMonth()),
          now: now,
        );
        expect(currentMonth.length, 2);

        final prevMonth = ActivityQueryProcessor.applyFilter(
          items,
          const ActivityFilter(dateRange: ActivityDateRange.previousMonth()),
          now: now,
        );
        expect(prevMonth.length, 1);
        expect(prevMonth.first.identity.key, 'fuel:2');

        // Custom range with reversed bounds & end-of-day inclusion
        final custom = ActivityQueryProcessor.applyFilter(
          items,
          ActivityFilter(
            dateRange: ActivityDateRange.custom(
              start: DateTime(2026, 5, 14),
              end: DateTime(2026, 4, 30),
            ),
          ),
          now: now,
        );
        expect(custom.length, 2);
        expect(custom.map((e) => e.identity.key), ['service:1', 'fuel:2']);
      },
    );

    test('performs case-insensitive search across title, station, workshop, notes & handles whitespace', () {
      expect(
        ActivityQueryProcessor.applyFilter(
          items,
          const ActivityFilter(searchQuery: '  dAgO  '),
          now: now,
        ).map((e) => e.identity.key),
        ['fuel:1'],
      );
      expect(
        ActivityQueryProcessor.applyFilter(
          items,
          const ActivityFilter(searchQuery: 'ahass'),
          now: now,
        ).map((e) => e.identity.key),
        ['service:1'],
      );
      expect(
        ActivityQueryProcessor.applyFilter(
          items,
          const ActivityFilter(searchQuery: 'touring'),
          now: now,
        ).map((e) => e.identity.key),
        ['fuel:1'],
      );
      expect(
        ActivityQueryProcessor.applyFilter(
          items,
          const ActivityFilter(searchQuery: 'ban & kaki'),
          now: now,
        ).map((e) => e.identity.key),
        ['service:2'],
      );
      expect(
        ActivityQueryProcessor.applyFilter(
          items,
          const ActivityFilter(searchQuery: '   '),
          now: now,
        ).length,
        4,
      );
    });

    test('sorts newest, oldest, highest cost, lowest cost with deterministic tie-breakers', () {
      final newest = ActivityQueryProcessor.applyFilter(
        items,
        const ActivityFilter(sortOrder: ActivitySortOrder.newestFirst),
        now: now,
      );
      expect(newest.map((e) => e.identity.key), [
        'fuel:1',
        'service:1',
        'fuel:2',
        'service:2',
      ]);

      final oldest = ActivityQueryProcessor.applyFilter(
        items,
        const ActivityFilter(sortOrder: ActivitySortOrder.oldestFirst),
        now: now,
      );
      expect(oldest.map((e) => e.identity.key), [
        'service:2',
        'fuel:2',
        'service:1',
        'fuel:1',
      ]);

      final highest = ActivityQueryProcessor.applyFilter(
        items,
        const ActivityFilter(sortOrder: ActivitySortOrder.highestCost),
        now: now,
      );
      expect(highest.map((e) => e.identity.key), [
        'service:2',
        'fuel:2',
        'fuel:1',
        'service:1',
      ]);

      final lowest = ActivityQueryProcessor.applyFilter(
        items,
        const ActivityFilter(sortOrder: ActivitySortOrder.lowestCost),
        now: now,
      );
      expect(lowest.map((e) => e.identity.key), [
        'service:1',
        'fuel:1',
        'fuel:2',
        'service:2',
      ]);

      // Identical timestamp, odometer, and numeric ID -> deterministic type order
      final sameTs = DateTime(2026, 5, 15, 12, 0);
      final collided = [
        makeService(id: 5, loggedAt: sameTs, odometer: 1000, totalCost: 50000),
        makeFuel(id: 5, loggedAt: sameTs, odometer: 1000, totalCost: 50000),
      ];
      final sortedCollided = ActivityQueryProcessor.applyFilter(
        collided,
        const ActivityFilter(sortOrder: ActivitySortOrder.newestFirst),
        now: now,
      );
      expect(sortedCollided.map((e) => e.identity.key), [
        'fuel:5',
        'service:5',
      ]);
    });

    test('groups chronologically with Hari ini / Kemarin / date and skips grouping for cost sorting', () {
      final sortedNewest = ActivityQueryProcessor.applyFilter(
        items,
        const ActivityFilter(sortOrder: ActivitySortOrder.newestFirst),
        now: now,
      );
      final groups = ActivityQueryProcessor.groupByDate(
        sortedNewest,
        sortOrder: ActivitySortOrder.newestFirst,
        now: now,
      );
      expect(groups.length, 4);
      expect(groups[0].label, 'Hari ini');
      expect(groups[1].label, 'Kemarin');
      expect(groups[2].label, '30 Apr 2026');
      expect(groups[3].label, '10 Mar 2026');

      final costGroups = ActivityQueryProcessor.groupByDate(
        sortedNewest,
        sortOrder: ActivitySortOrder.highestCost,
        now: now,
      );
      expect(costGroups, isEmpty);
    });

    test('summarizes period items accurately including Rp0 service and empty state', () {
      final emptySummary = ActivityQueryProcessor.summarize(const []);
      expect(emptySummary.totalCount, 0);
      expect(emptySummary.combinedExpense, 0);
      expect(emptySummary.fuelPercentage, 0);
      expect(emptySummary.servicePercentage, 0);

      final summary = ActivityQueryProcessor.summarize(items);
      expect(summary.totalCount, 4);
      expect(summary.fuelCount, 2);
      expect(summary.serviceCount, 2);
      expect(summary.totalFuelExpense, 170000);
      expect(summary.totalServiceExpense, 250000);
      expect(summary.combinedExpense, 420000);
      expect(summary.fuelPercentage, closeTo(40.476, 0.01));
      expect(summary.servicePercentage, closeTo(59.524, 0.01));
    });
  });
}
