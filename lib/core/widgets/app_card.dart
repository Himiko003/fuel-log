import 'package:flutter/material.dart';

import '../../app/theme/app_spacing.dart';

/// Standard Modern Automotive Minimalism card with 1px border and zero elevation.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final resolvedBorderColor = borderColor ?? theme.colorScheme.outline;
    final resolvedBackground = backgroundColor ?? theme.colorScheme.surface;

    final content = Padding(padding: padding, child: child);

    return Material(
      color: resolvedBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
        side: BorderSide(color: resolvedBorderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap != null ? InkWell(onTap: onTap, child: content) : content,
    );
  }
}
