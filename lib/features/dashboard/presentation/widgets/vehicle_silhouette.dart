import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/database/tables/vehicles_table.dart';

/// Minimalist automotive vector silhouette rendered via [CustomPaint].
class VehicleSilhouette extends StatelessWidget {
  const VehicleSilhouette({
    super.key,
    required this.type,
    this.size = 76,
    this.strokeColor,
  });

  final VehicleType type;
  final double size;
  final Color? strokeColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.68,
      child: CustomPaint(
        painter: _VehicleSilhouettePainter(
          type: type,
          strokeColor: strokeColor ?? AppColors.mint.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _VehicleSilhouettePainter extends CustomPainter {
  const _VehicleSilhouettePainter({
    required this.type,
    required this.strokeColor,
  });

  final VehicleType type;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width < 40 ? 1.5 : 2.0;

    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = strokeColor.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;

    final accentPaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    switch (type) {
      case VehicleType.car:
        final body = Path()
          ..moveTo(w * 0.08, h * 0.72)
          ..lineTo(w * 0.08, h * 0.54)
          ..quadraticBezierTo(w * 0.11, h * 0.43, w * 0.24, h * 0.41)
          ..lineTo(w * 0.37, h * 0.22)
          ..quadraticBezierTo(w * 0.53, h * 0.18, w * 0.69, h * 0.24)
          ..lineTo(w * 0.81, h * 0.42)
          ..quadraticBezierTo(w * 0.93, h * 0.44, w * 0.94, h * 0.58)
          ..lineTo(w * 0.94, h * 0.72)
          ..close();
        canvas.drawPath(body, fillPaint);
        canvas.drawPath(body, strokePaint);
        // Cabin window line
        final cabin = Path()
          ..moveTo(w * 0.31, h * 0.41)
          ..lineTo(w * 0.40, h * 0.27)
          ..lineTo(w * 0.64, h * 0.27)
          ..lineTo(w * 0.74, h * 0.41);
        canvas.drawPath(cabin, strokePaint);
        // Wheels
        canvas.drawCircle(Offset(w * 0.25, h * 0.72), w * 0.095, strokePaint);
        canvas.drawCircle(Offset(w * 0.76, h * 0.72), w * 0.095, strokePaint);
        canvas.drawCircle(Offset(w * 0.25, h * 0.72), w * 0.032, accentPaint);
        canvas.drawCircle(Offset(w * 0.76, h * 0.72), w * 0.032, accentPaint);

      case VehicleType.motorcycle:
        // Modern scooter / motorcycle silhouette (distinct from a bicycle)
        final scooterBody = Path()
          ..moveTo(w * 0.16, h * 0.56)
          ..quadraticBezierTo(w * 0.18, h * 0.40, w * 0.30, h * 0.38)
          ..lineTo(w * 0.44, h * 0.40) // contoured seat
          ..quadraticBezierTo(
            w * 0.52,
            h * 0.44,
            w * 0.54,
            h * 0.56,
          ) // step-through
          ..lineTo(w * 0.62, h * 0.56)
          ..lineTo(w * 0.68, h * 0.30) // front leg shield
          ..lineTo(w * 0.76, h * 0.30)
          ..quadraticBezierTo(
            w * 0.84,
            h * 0.44,
            w * 0.82,
            h * 0.58,
          ) // front fairing
          ..lineTo(w * 0.66, h * 0.64)
          ..lineTo(w * 0.24, h * 0.64)
          ..close();
        canvas.drawPath(scooterBody, fillPaint);
        canvas.drawPath(scooterBody, strokePaint);

        // Handlebar & mirror
        final handlebar = Path()
          ..moveTo(w * 0.68, h * 0.30)
          ..lineTo(w * 0.63, h * 0.18)
          ..lineTo(w * 0.72, h * 0.18);
        canvas.drawPath(handlebar, strokePaint);

        // Headlight accent
        canvas.drawCircle(Offset(w * 0.77, h * 0.36), w * 0.032, accentPaint);

        // Rear & front scooter tires
        canvas.drawCircle(Offset(w * 0.25, h * 0.72), w * 0.115, strokePaint);
        canvas.drawCircle(Offset(w * 0.76, h * 0.72), w * 0.115, strokePaint);
        canvas.drawCircle(Offset(w * 0.25, h * 0.72), w * 0.038, accentPaint);
        canvas.drawCircle(Offset(w * 0.76, h * 0.72), w * 0.038, accentPaint);

      case VehicleType.other:
        // Utility van / pickup silhouette
        final vanBody = Path()
          ..moveTo(w * 0.09, h * 0.72)
          ..lineTo(w * 0.09, h * 0.30)
          ..lineTo(w * 0.64, h * 0.30)
          ..lineTo(w * 0.64, h * 0.42)
          ..lineTo(w * 0.80, h * 0.42)
          ..lineTo(w * 0.91, h * 0.56)
          ..lineTo(w * 0.91, h * 0.72)
          ..close();
        canvas.drawPath(vanBody, fillPaint);
        canvas.drawPath(vanBody, strokePaint);
        canvas.drawCircle(Offset(w * 0.26, h * 0.72), w * 0.095, strokePaint);
        canvas.drawCircle(Offset(w * 0.76, h * 0.72), w * 0.095, strokePaint);
        canvas.drawCircle(Offset(w * 0.26, h * 0.72), w * 0.032, accentPaint);
        canvas.drawCircle(Offset(w * 0.76, h * 0.72), w * 0.032, accentPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _VehicleSilhouettePainter oldDelegate) {
    return oldDelegate.type != type || oldDelegate.strokeColor != strokeColor;
  }
}
