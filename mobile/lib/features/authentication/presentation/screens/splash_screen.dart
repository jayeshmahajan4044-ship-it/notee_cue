import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/notee_logo.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.94, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const NoteeLogoMark(size: 64),
        const SizedBox(height: AppSpacing.s16),
        Text(
          'Notee',
          style: context.textTheme.displayMedium?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -1.0,
          ),
        ),
        const SizedBox(height: AppSpacing.s8),
        Text(
          'Personal task clarity',
          style: context.textTheme.bodyMedium?.copyWith(
            color: colors.secondaryText,
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: Center(
          child: reduceMotion
              ? content
              : FadeTransition(
                  opacity: _opacity,
                  child: ScaleTransition(scale: _scale, child: content),
                ),
        ),
      ),
    );
  }
}
