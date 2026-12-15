import '../../../core/database/app_database.dart';
import '../../../core/database/tables/service_logs_table.dart';
import '../../../core/utils/formatters.dart';

/// Discriminator for unified activity transactions.
enum ActivityType { fuel, service }

/// Collision-free composite identity (`fuel:<id>` or `service:<id>`)
/// preventing ID collisions between `fuel_logs` and `service_logs`.
class ActivityIdentity {
  const ActivityIdentity({required this.type, required this.id});

  final ActivityType type;
  final int id;

  /// Canonical string representation suitable for GoRouter path/query params.
  String get key => '${type.name}:$id';

  /// Parses strings such as `fuel:1` or `service:12`. Returns `null` if invalid.
  static ActivityIdentity? tryParse(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;

    final type = switch (parts[0]) {
      'fuel' => ActivityType.fuel,
      'service' => ActivityType.service,
      _ => null,
    };
    final id = int.tryParse(parts[1]);
    if (type == null || id == null || id <= 0) return null;
    return ActivityIdentity(type: type, id: id);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActivityIdentity && type == other.type && id == other.id;

  @override
  int get hashCode => Object.hash(type, id);

  @override
  String toString() => key;
}

/// Localized Indonesian display label for [ServiceCategory].
String serviceCategoryLabel(ServiceCategory category) {
  return switch (category) {
    ServiceCategory.oil => 'Oli & Pelumas',
    ServiceCategory.tire => 'Ban & Kaki-kaki',
    ServiceCategory.brake => 'Sistem Rem',
    ServiceCategory.engine => 'Mesin & Transmisi',
    ServiceCategory.electrical => 'Kelistrikan & Aki',
    ServiceCategory.body => 'Bodi & Eksterior',
    ServiceCategory.tax => 'Pajak & Dokumen',
    ServiceCategory.other => 'Lainnya',
  };
}

/// Unified typed representation of either a [FuelLog] or a [ServiceLog].
sealed class ActivityItem {
  const ActivityItem();

  ActivityIdentity get identity;
  int get id;
  ActivityType get type;
  int get vehicleId;
  DateTime get loggedAt;
  int get odometer;
  double get totalCost;
  String get title;
  String get subtitle;
  String? get locationName;
  String? get notes;
  DateTime get createdAt;
  DateTime get updatedAt;
}

/// Unified activity wrapper around a [FuelLog] preserving original values.
final class FuelActivityItem extends ActivityItem {
  const FuelActivityItem(this.log);

  final FuelLog log;

  @override
  ActivityIdentity get identity =>
      ActivityIdentity(type: ActivityType.fuel, id: log.id);

  @override
  int get id => log.id;

  @override
  ActivityType get type => ActivityType.fuel;

  @override
  int get vehicleId => log.vehicleId;

  @override
  DateTime get loggedAt => log.loggedAt;

  @override
  int get odometer => log.odometer;

  @override
  double get totalCost => log.totalCost;

  @override
  String get title {
    final fuel = log.fuelType?.trim();
    if (fuel == null || fuel.isEmpty) return 'Isi BBM';
    return 'Isi BBM $fuel';
  }

  @override
  String get subtitle {
    final tankLabel = log.isFullTank ? 'Tangki penuh' : 'Isi sebagian';
    return '${AppFormatters.formatVolumePrecise(log.volumeLiters)} · $tankLabel';
  }

  String? get fuelType => log.fuelType;
  double get volumeLiters => log.volumeLiters;
  double get pricePerLiter => log.pricePerLiter;
  bool get isFullTank => log.isFullTank;
  String? get stationName => log.stationName;

  @override
  String? get locationName => log.stationName;

  @override
  String? get notes => log.notes;

  @override
  DateTime get createdAt => log.createdAt;

  @override
  DateTime get updatedAt => log.updatedAt;
}

/// Unified activity wrapper around a [ServiceLog] preserving original values.
final class ServiceActivityItem extends ActivityItem {
  const ServiceActivityItem(this.log);

  final ServiceLog log;

  @override
  ActivityIdentity get identity =>
      ActivityIdentity(type: ActivityType.service, id: log.id);

  @override
  int get id => log.id;

  @override
  ActivityType get type => ActivityType.service;

  @override
  int get vehicleId => log.vehicleId;

  @override
  DateTime get loggedAt => log.loggedAt;

  @override
  int get odometer => log.odometer;

  @override
  double get totalCost => log.totalCost;

  @override
  String get title => log.title;

  @override
  String get subtitle => categoryLabel;

  ServiceCategory get category => log.category;
  String get categoryLabel => serviceCategoryLabel(log.category);
  String? get workshopName => log.workshopName;

  @override
  String? get locationName => log.workshopName;

  @override
  String? get notes => log.notes;

  @override
  DateTime get createdAt => log.createdAt;

  @override
  DateTime get updatedAt => log.updatedAt;
}
