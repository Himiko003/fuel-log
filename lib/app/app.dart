import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_strings.dart';
import '../core/providers/theme_provider.dart';
import '../features/reminders/presentation/providers/reminder_providers.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

/// Root widget for FuelLog.
class FuelLogApp extends ConsumerStatefulWidget {
  const FuelLogApp({super.key});

  @override
  ConsumerState<FuelLogApp> createState() => _FuelLogAppState();
}

class _FuelLogAppState extends ConsumerState<FuelLogApp> {
  late final AppLifecycleListener _lifecycle;
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onStateChange: _onLifecycle);
    final current = WidgetsBinding.instance.lifecycleState;
    if (current == null || current == AppLifecycleState.resumed) {
      _scheduleMidnight();
    }
  }

  void _onLifecycle(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    } else {
      _midnight?.cancel();
    }
  }

  void _refresh() {
    ref.invalidate(remindersByVehicleProvider);
    ref.invalidate(reminderDetailProvider);
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = ref.read(reminderClockProvider)().toLocal();
    final next = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(next.difference(now), _refresh);
  }

  @override
  void dispose() {
    _midnight?.cancel();
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en'), Locale('id', 'ID')],
    );
  }
}
