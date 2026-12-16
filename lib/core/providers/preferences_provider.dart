import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/garage/data/vehicle_data_providers.dart';
import '../database/app_database.dart';

/// Provides [SharedPreferences] when initialized at app startup.
///
/// Defaults to `null` so widget tests that do not override it still run cleanly.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

abstract final class PreferenceKeys {
  static const String hasCompletedOnboarding = 'has_completed_onboarding';
  static const String activeVehicleId = 'active_vehicle_id';
  static const String themeMode = 'theme_mode';
}

/// Persists whether the user has completed the initial onboarding flow.
class OnboardingNotifier extends Notifier<bool> {
  @override
  bool build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs?.getBool(PreferenceKeys.hasCompletedOnboarding) ?? false;
  }

  Future<void> completeOnboarding() async {
    state = true;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setBool(PreferenceKeys.hasCompletedOnboarding, true);
  }

  Future<void> resetOnboarding() async {
    state = false;
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.setBool(PreferenceKeys.hasCompletedOnboarding, false);
  }
}

final hasCompletedOnboardingProvider =
    NotifierProvider<OnboardingNotifier, bool>(OnboardingNotifier.new);

/// Resolves a preference against the ordered list of available vehicles.
Vehicle? resolveActiveVehicle(List<Vehicle> vehicles, int? id) {
  for (final vehicle in vehicles) {
    if (vehicle.id == id) return vehicle;
  }
  return vehicles.firstOrNull;
}

/// Persists selection and reconciles it when vehicle availability changes.
class ActiveVehicleIdNotifier extends Notifier<int?> {
  Future<void> _pending = Future.value();
  bool _needsPersistence = false;

  @override
  int? build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    ref.listen(vehiclesStreamProvider, (_, next) {
      if (next is AsyncData<List<Vehicle>>) _scheduleReconciliation();
    }, fireImmediately: true);
    return prefs?.getInt(PreferenceKeys.activeVehicleId);
  }

  void _scheduleReconciliation() {
    unawaited(
      reconcile().catchError((Object _) {
        // The resolved vehicle remains usable. Retry on the next list event,
        // explicit reconciliation, or application restart.
      }),
    );
  }

  Future<void> reconcile() => _serialize(() async {
    final vehicles = await ref
        .read(vehicleRepositoryProvider)
        .getActiveVehicles();
    if (!ref.mounted) return;
    final id = resolveActiveVehicle(vehicles, state)?.id;
    if (id == state && !_needsPersistence) return;
    // Keep the effective fallback even if the preference store is down.
    // A later restore must not displace this still-available selection.
    if (id != state) state = id;
    _needsPersistence = true;
    await _persist(id);
  });

  Future<void> setActiveVehicleId(int? id) {
    if (id == null) return reconcile();
    return _serialize(() async {
      final vehicle = await ref
          .read(vehicleRepositoryProvider)
          .getVehicleById(id);
      if (!ref.mounted) return;
      if (vehicle == null || vehicle.isArchived) {
        throw ArgumentError.value(id, 'id', 'Kendaraan tidak tersedia');
      }
      await _persist(id);
    });
  }

  Future<void> _serialize(Future<void> Function() operation) {
    final result = _pending.then((_) async {
      if (ref.mounted) await operation();
    });
    _pending = result.catchError((Object _) {});
    return result;
  }

  Future<void> _persist(int? id) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      try {
        final saved = id == null
            ? await prefs.remove(PreferenceKeys.activeVehicleId)
            : await prefs.setInt(PreferenceKeys.activeVehicleId, id);
        if (!saved) throw StateError('Gagal menyimpan kendaraan aktif');
      } catch (_) {
        // SharedPreferences updates its cache before writing to the platform.
        await prefs.reload();
        rethrow;
      }
    }
    if (ref.mounted) {
      _needsPersistence = false;
      if (state != id) state = id;
    }
  }
}

final activeVehicleIdProvider = NotifierProvider<ActiveVehicleIdNotifier, int?>(
  ActiveVehicleIdNotifier.new,
);
