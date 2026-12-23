import 'package:intl/intl.dart';

class DateFormatter {
  DateFormatter._();

  static String greetingForHour(int hour) {
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String headerDate(DateTime date) {
    return DateFormat('EEE, d MMM').format(date);
  }

  static String shortDayMonth(DateTime date) {
    return DateFormat('d MMM').format(date);
  }

  static String fullDate(DateTime date) {
    return DateFormat('d MMM yyyy').format(date);
  }

  static String fullDateTime(DateTime date) {
    return DateFormat('d MMM yyyy · h:mm a').format(date.toLocal());
  }

  static String timeOnly(DateTime date) {
    return DateFormat('h:mm a').format(date.toLocal());
  }

  static String dueLabel(DateTime? dueDate, {bool isCompleted = false}) {
    if (dueDate == null) return 'No due date';
    final local = dueDate.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(local.year, local.month, local.day);
    final diffDays = target.difference(today).inDays;

    final hasExplicitTime = local.hour != 23 || local.minute != 59;
    final timeSuffix = hasExplicitTime ? ' · ${timeOnly(local)}' : '';

    if (!isCompleted && local.isBefore(now)) {
      if (diffDays == 0) return 'Overdue${hasExplicitTime ? ' · ${timeOnly(local)}' : ''}';
      return 'Overdue · ${DateFormat('d MMM').format(local)}';
    }

    if (diffDays == 0) return 'Today$timeSuffix';
    if (diffDays == 1) return 'Tomorrow$timeSuffix';
    if (diffDays == -1) return 'Yesterday$timeSuffix';
    return '${DateFormat('d MMM').format(local)}$timeSuffix';
  }

  static bool isSameCalendarDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }
}
