import 'package:flutter/material.dart' show TimeOfDay;

/// Today, as the seasonal things see it. Tests set their own.
DateTime Function() today = DateTime.now;

/// What a clock on the wall shows. Tests set their own, so their pictures don't change during the day.
TimeOfDay Function(DateTime) timeOf = TimeOfDay.fromDateTime;

/// The moment the next year begins on this phone's clock, during the last days of the old one.
DateTime? newYearAhead(DateTime now) {
  final midnight = DateTime(now.year + 1);
  return midnight.difference(now) <= const Duration(days: 5) ? midnight : null;
}

/// Whether this is the exact start of a year here.
bool startsYear(DateTime t) => t.month == 1 && t.day == 1 && t.hour == 0 && t.minute == 0;

/// The New Year face can only be earned until it has been midnight everywhere.
bool canStillEarnNewYear(int year, DateTime now) => now.isBefore(DateTime.utc(year, 1, 1, 14));

/// "4:05:09", "5:09", then "9".
String countdownText(int ms) {
  final s = (ms / 1000).ceil();
  if (s <= 10) return '${s < 0 ? 0 : s}';
  String two(int n) => n.toString().padLeft(2, '0');
  final (h, m) = (s ~/ 3600, s ~/ 60 % 60);
  if (h >= 48) return '${h ~/ 24} days';
  return h > 0 ? '$h:${two(m)}:${two(s % 60)}' : '$m:${two(s % 60)}';
}
