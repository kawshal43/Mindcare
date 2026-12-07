import 'package:mindcare_core/mindcare_core.dart';

String formatCampusMinutes(int minutes) {
  final hour = (minutes ~/ 60).toString().padLeft(2, '0');
  final minute = (minutes % 60).toString().padLeft(2, '0');
  return '$hour:$minute';
}

String formatCampusDateFields(DateTime campusDate) {
  return '${campusDate.day}/${campusDate.month}/${campusDate.year}';
}

String formatSessionStart(DateTime instant) {
  final campusTime = toCampusTime(instant);
  return '${formatCampusDateFields(campusTime)} at '
      '${formatCampusMinutes(campusTime.hour * 60 + campusTime.minute)}';
}

bool isSessionOnCampusDate(DateTime instant, DateTime campusDate) {
  final campusTime = toCampusTime(instant);
  return campusTime.year == campusDate.year &&
      campusTime.month == campusDate.month &&
      campusTime.day == campusDate.day;
}

String sessionStatusLabel(String status) {
  if (status == 'requested') return 'Requested';
  if (status == 'scheduled') return 'Scheduled';
  if (status == 'declined') return 'Declined';
  if (status == 'cancelled') return 'Cancelled';
  return 'Unknown status';
}

String sessionModeLabel(String mode) {
  if (mode == 'online') return 'Online';
  if (mode == 'campus') return 'Campus';
  return 'Not specified';
}
