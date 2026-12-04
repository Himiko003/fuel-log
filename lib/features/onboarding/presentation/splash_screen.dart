import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/constants/app_strings.dart';
import '../../../core/providers/preferences_provider.dart';
import '../../garage/presentation/providers/vehicle_providers.dart';

/// Initial launch screen that resolves onboarding and vehicle state.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({
    super.key,
    this.minimumDuration = const Duration(milliseconds: 650),
  });

  final Duration minimumDuration;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;

  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _scaleAnimation = Tween<double>(
      begin: 0.94,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
    _resolveInitialRoute();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _resolveInitialRoute() async {
    setState(() => _errorMessage = null);

    try {
      final minDelay = Future<void>.delayed(widget.minimumDuration);
      final hasCompletedOnboarding = ref.read(hasCompletedOnboardingProvider);
      final vehiclesFuture = ref
          .read(vehicleRepositoryProvider)
          .getActiveVehicles();

      final results = await Future.wait([minDelay, vehiclesFuture]);
      final vehicles = results[1] as List;

      if (!mounted) return;

      if (!hasCompletedOnboarding) {
        context.go(AppRoutes.onboarding);
      } else if (vehicles.isEmpty) {
        context.go(AppRoutes.vehicleSetup);
      } else {
        context.go(AppRoutes.home);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final brandMark = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            color: AppColors.deepForest,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          child: const Icon(LucideIcons.fuel, color: AppColors.mint, size: 32),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(AppStrings.appName, style: theme.textTheme.displayLarge),
        const SizedBox(height: AppSpacing.xs),
        Text(
          AppStrings.appTagline,
          style: theme.textTheme.bodyMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.xxl),
        if (_errorMessage != null) ...[
          Text(
            AppStrings.splashErrorTitle,
            style: theme.textTheme.titleMedium?.copyWith(
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton(
            onPressed: _resolveInitialRoute,
            child: const Text(AppStrings.splashRetry),
          ),
        ] else ...[
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(AppStrings.splashLoading, style: theme.textTheme.labelSmall),
        ],
      ],
    );

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: disableAnimations
                ? brandMark
                : FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: brandMark,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
