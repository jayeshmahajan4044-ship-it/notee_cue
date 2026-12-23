import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class PocketPalOledPreview extends StatelessWidget {
  const PocketPalOledPreview({
    super.key,
    required this.cards,
    this.headerTitle = 'NOTEE GLANCE',
    this.pinnedTitle = '',
    this.cardIndex = 0,
    this.onTap,
    this.isBlinking = false,
  });

  final List<String> cards;
  final String headerTitle;
  final String pinnedTitle;
  final int cardIndex;
  final VoidCallback? onTap;
  final bool isBlinking;

  static const Color _oledBg = Color(0xFF070A0F);
  static const Color _oledPixel = Color(0xFFE0F6FF);
  static const Color _oledDimPixel = Color(0xFF9AC5D8);

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;

    final frame = Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF181B22),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: colors.isDark ? colors.border : const Color(0xFF2D323E),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 2.0,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _oledBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFF28303D), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    headerTitle,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: _oledPixel,
                      height: 1.0,
                    ),
                  ),
                  Row(
                    children: [
                      _MiniRoboEye(blinking: isBlinking),
                      const SizedBox(width: 4),
                      _MiniRoboEye(blinking: isBlinking),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Container(height: 1, color: _oledDimPixel),
              const Spacer(),
              if (pinnedTitle.trim().isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    pinnedTitle.trim(),
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: _oledPixel,
                      height: 1.1,
                    ),
                  ),
                ),
                Container(height: 1, color: _oledDimPixel),
                const SizedBox(height: 3),
                for (var offset = 0; offset < (cards.length < 2 ? cards.length : 2); offset++) ...[
                  _OledCardRow(
                    text: _cardAt((cardIndex + offset) % cards.length),
                    highlighted: offset == 0,
                  ),
                  if (offset == 0 && cards.length > 1) const SizedBox(height: 3),
                ],
              ] else ...[
                for (var offset = 0; offset < (cards.length < 3 ? cards.length : 3); offset++) ...[
                  _OledCardRow(
                    text: _cardAt((cardIndex + offset) % cards.length),
                    highlighted: offset == 0,
                  ),
                  if (offset < (cards.length < 3 ? cards.length : 3) - 1)
                    const SizedBox(height: 3),
                ],
              ],
              const Spacer(),
              const Text(
                'TAP:NEXT   HOLD:ROBO',
                textAlign: TextAlign.left,
                style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 9,
                  letterSpacing: 0.6,
                  color: _oledDimPixel,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (onTap == null) return frame;
    return GestureDetector(onTap: onTap, child: frame);
  }

  String _cardAt(int index) {
    if (index >= 0 && index < cards.length) {
      final value = cards[index].trim();
      if (value.isNotEmpty) return value;
    }
    return '';
  }
}

class _MiniRoboEye extends StatelessWidget {
  const _MiniRoboEye({required this.blinking});

  final bool blinking;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 6,
      height: blinking ? 2 : 8,
      decoration: BoxDecoration(
        color: PocketPalOledPreview._oledPixel,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class _OledCardRow extends StatelessWidget {
  const _OledCardRow({
    required this.text,
    required this.highlighted,
  });

  final String text;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: highlighted ? PocketPalOledPreview._oledPixel : Colors.transparent,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: 12,
          fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
          letterSpacing: 0.7,
          color: highlighted
              ? PocketPalOledPreview._oledBg
              : PocketPalOledPreview._oledPixel,
          height: 1.1,
        ),
      ),
    );
  }
}
