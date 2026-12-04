import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

/// Persists the currently selected active vehicle ID.
class ActiveVehicleIdNotifier extends Notifier<int?> {
  @override
  int? build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    return prefs?.getInt(PreferenceKeys.activeVehicleId);
  }

  Future<void> setActiveVehicleId(int? id) async {
    state = id;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return;
    if (id == null) {
      await prefs.remove(PreferenceKeys.activeVehicleId);
    } else {
      await prefs.setInt(PreferenceKeys.activeVehicleId, id);
    }
  }
}

final activeVehicleIdProvider = NotifierProvider<ActiveVehicleIdNotifier, int?>(
  ActiveVehicleIdNotifier.new,
);
