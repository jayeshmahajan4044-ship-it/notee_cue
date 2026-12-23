import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

class NoteePrimaryButton extends StatefulWidget {
  const NoteePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingBadgeIcon,
    this.isLoading = false,
    this.backgroundColor,
    this.foregroundColor,
    this.height = 54,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? leadingIcon;
  final IconData? trailingBadgeIcon;
  final bool isLoading;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double height;

  @override
  State<NoteePrimaryButton> createState() => _NoteePrimaryButtonState();
}

class _NoteePrimaryButtonState extends State<NoteePrimaryButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final bg = widget.backgroundColor ?? colors.ctaBackground;
    final fg = widget.foregroundColor ?? colors.ctaForeground;
    final disabled = widget.onPressed == null || widget.isLoading;

    return AnimatedScale(
      scale: _pressed && !disabled ? 0.985 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Material(
        color: disabled ? bg.withValues(alpha: 0.55) : bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.pill),
          onTap: disabled ? null : widget.onPressed,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          child: SizedBox(
            height: widget.height,
            width: double.infinity,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: widget.trailingBadgeIcon != null
                    ? AppSpacing.s8
                    : AppSpacing.s20,
              ),
              child: widget.isLoading
                  ? Center(
                      child: SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: fg,
                        ),
                      ),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.trailingBadgeIcon != null)
                          const SizedBox(width: 40),
                        if (widget.leadingIcon != null) ...[
                          Icon(widget.leadingIcon, size: 18, color: fg),
                          const SizedBox(width: AppSpacing.s8),
                        ],
                        Expanded(
                          child: Text(
                            widget.label,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelLarge?.copyWith(
                              color: fg,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (widget.trailingBadgeIcon != null)
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: colors.primaryAccent,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              widget.trailingBadgeIcon,
                              size: 18,
                              color: colors.onPrimaryAccent,
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
