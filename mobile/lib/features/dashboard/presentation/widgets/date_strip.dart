import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/utils/date_formatter.dart';

class HorizontalDateStrip extends StatelessWidget {
  const HorizontalDateStrip({
    super.key,
    required this.selectedDate,
    required this.onSelectDate,
    this.daysBefore = 2,
    this.daysAfter = 11,
  });

  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;
  final int daysBefore;
  final int daysAfter;

  @override
  Widget build(BuildContext context) {
    final colors = context.noteeColors;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dates = List.generate(
      daysBefore + daysAfter + 1,
      (index) => today.add(Duration(days: index - daysBefore)),
    );

    return SizedBox(
      height: 68,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: dates.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.s8),
        itemBuilder: (context, index) {
          final date = dates[index];
          final selected = DateFormatter.isSameCalendarDay(date, selectedDate);
          final isToday = DateFormatter.isSameCalendarDay(date, today);

          return InkWell(
            onTap: () => onSelectDate(date),
            borderRadius: BorderRadius.circular(AppRadii.button),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              width: 58,
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.s8),
              decoration: BoxDecoration(
                color: selected ? colors.primaryAccent : colors.primarySurface,
                borderRadius: BorderRadius.circular(AppRadii.button),
                border: Border.all(
                  color: selected
                      ? colors.primaryAccent
                      : (isToday ? colors.secondaryAccent : colors.border),
                  width: isToday && !selected ? 1.4 : 1,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    DateFormat('d').format(date),
                    style: context.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? colors.onPrimaryAccent
                          : colors.primaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('MMM').format(date),
                    style: context.textTheme.labelSmall?.copyWith(
                      color: selected
                          ? colors.onPrimaryAccent
                          : colors.secondaryText,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
