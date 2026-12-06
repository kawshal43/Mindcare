const campusTimeOffset = Duration(hours: 5, minutes: 30);

// Read the calendar fields directly; this value represents the campus clock.
DateTime toCampusTime(DateTime instant) {
  return instant.toUtc().add(campusTimeOffset);
}

DateTime campusTimeToUtc(DateTime date,
    {required int hour, required int minute}) {
  if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
    throw ArgumentError('Choose a valid time.');
  }
  return DateTime.utc(date.year, date.month, date.day, hour, minute)
      .subtract(campusTimeOffset);
}
