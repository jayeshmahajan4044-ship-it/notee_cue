import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NoteeLogoMark extends StatelessWidget {
  const NoteeLogoMark({
    super.key,
    this.size = 40,
  });

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colors.isDark ? const Color(0xFF17181D) : colors.primaryText,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: colors.isDark ? Border.all(color: colors.border, width: 1) : null,
      ),
      child: CustomPaint(
        painter: _NoteeMarkPainter(
          accentColor: colors.primaryAccent,
        ),
      ),
    );
  }
}

class _NoteeMarkPainter extends CustomPainter {
  const _NoteeMarkPainter({required this.accentColor});

  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final strokePaint = Paint()
      ..color = accentColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Open-right C-bracket
    final cPath = Path()
      ..moveTo(w * 0.56, h * 0.25)
      ..lineTo(w * 0.34, h * 0.25)
      ..quadraticBezierTo(w * 0.23, h * 0.25, w * 0.23, h * 0.36)
      ..lineTo(w * 0.23, h * 0.64)
      ..quadraticBezierTo(w * 0.23, h * 0.75, w * 0.34, h * 0.75)
      ..lineTo(w * 0.50, h * 0.75);
    canvas.drawPath(cPath, strokePaint);

    // Sweeping checkmark
    final checkPath = Path()
      ..moveTo(w * 0.38, h * 0.50)
      ..lineTo(w * 0.48, h * 0.60)
      ..lineTo(w * 0.75, h * 0.27);
    canvas.drawPath(checkPath, strokePaint);

    // Two vertical pill eyes at bottom-right
    final pillPaint = Paint()..color = accentColor;
    final pillW = w * 0.08;
    final pillH = h * 0.145;
    final pillRadius = Radius.circular(pillW * 0.5);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.63, h * 0.675),
          width: pillW,
          height: pillH,
        ),
        pillRadius,
      ),
      pillPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(w * 0.755, h * 0.675),
          width: pillW,
          height: pillH,
        ),
        pillRadius,
      ),
      pillPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _NoteeMarkPainter oldDelegate) =>
      oldDelegate.accentColor != accentColor;
}

class NoteeBrandHeader extends StatelessWidget {
  const NoteeBrandHeader({
    super.key,
    this.markSize = 36,
    this.fontSize = 22,
  });

  final double markSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final cueColor =
        colors.isDark ? colors.primaryAccent : const Color(0xFF6BA300);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        NoteeLogoMark(size: markSize),
        const SizedBox(width: AppSpacing.s12),
        RichText(
          text: TextSpan(
            style: context.textTheme.headlineMedium?.copyWith(
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
            children: [
              TextSpan(
                text: 'Notee ',
                style: TextStyle(color: colors.primaryText),
              ),
              TextSpan(
                text: 'Cue',
                style: TextStyle(color: cueColor),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
