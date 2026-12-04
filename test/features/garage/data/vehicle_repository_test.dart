import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fuel_log/core/database/app_database.dart';
import 'package:fuel_log/core/database/tables/vehicles_table.dart';
import 'package:fuel_log/features/garage/data/vehicle_repository.dart';

void main() {
  late AppDatabase db;
  late VehicleRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = VehicleRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('creates and queries active vehicles with normalized fields', () async {
    final id = await repository.createVehicle(
      name: '  Honda HR-V  ',
      type: VehicleType.car,
      brand: 'Honda',
      model: 'HR-V SE',
      plateNumber: 'b 1234 abc',
      fuelType: 'Pertamax',
      initialOdometer: 12500,
      tankCapacity: 40,
    );

    final vehicles = await repository.getActiveVehicles();
    expect(vehicles, hasLength(1));
    expect(vehicles.first.id, id);
    expect(vehicles.first.name, 'Honda HR-V');
    expect(vehicles.first.plateNumber, 'B 1234 ABC');
    expect(vehicles.first.initialOdometer, 12500);
    expect(vehicles.first.tankCapacity, 40);
  });

  test(
    'rejects empty name, negative odometer, and non-positive tank capacity',
    () async {
      expect(
        () => repository.createVehicle(name: '   ', type: VehicleType.car),
        throwsArgumentError,
      );

      expect(
        () => repository.createVehicle(
          name: 'Vario 160',
          type: VehicleType.motorcycle,
          initialOdometer: -10,
        ),
        throwsArgumentError,
      );

      expect(
        () => repository.createVehicle(
          name: 'Vario 160',
          type: VehicleType.motorcycle,
          tankCapacity: 0,
        ),
        throwsArgumentError,
      );
    },
  );
}
