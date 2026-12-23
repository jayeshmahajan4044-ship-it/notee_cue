import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NoteeSkeletonBox extends StatefulWidget {
  const NoteeSkeletonBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.radius = AppRadii.cardCompact,
  });

  final double width;
  final double height;
  final double radius;

  @override
  State<NoteeSkeletonBox> createState() => _NoteeSkeletonBoxState();
}

class _NoteeSkeletonBoxState extends State<NoteeSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = 0.45 + (_controller.value * 0.35);
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: colors.secondarySurface.withValues(alpha: alpha),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

class TaskListSkeleton extends StatelessWidget {
  const TaskListSkeleton({super.key, this.itemCount = 4});

  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        itemCount,
        (index) => Padding(
          padding: EdgeInsets.only(
            bottom: index == itemCount - 1 ? 0 : AppSpacing.s12,
          ),
          child: const NoteeSkeletonBox(height: 88, radius: AppRadii.cardCompact),
        ),
      ),
    );
  }
}
