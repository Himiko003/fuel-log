/// Route paths for FuelLog navigation.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String onboarding = '/onboarding';
  static const String vehicleSetup = '/vehicle-setup';

  static const String home = '/home';
  static const String activity = '/activity';
  static const String insights = '/insights';
  static const String garage = '/garage';
  static const String garageAdd = '/garage/add';
  static String vehicleDetail(int id) => '/garage/$id';
  static String vehicleEdit(int id) => '/garage/$id/edit';
  static String vehicleHistory(int id) => '/garage/$id/history';

  static const String addFuel = '/add-fuel';
  static const String addService = '/add-service';

  static String activityDetail(int vehicleId, String identityKey) =>
      '/activity/$vehicleId/$identityKey';

  static String activityEdit(int vehicleId, String identityKey) =>
      '/activity/$vehicleId/$identityKey/edit';
}
