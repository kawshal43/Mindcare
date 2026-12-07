String riskAlertStatusLabel(String status) {
  if (status == 'new') {
    return 'New';
  }
  if (status == 'acknowledged') {
    return 'Acknowledged';
  }
  if (status == 'reviewed') {
    return 'Reviewed';
  }
  return 'Unknown status';
}

String formatAlertTime(DateTime? value) {
  if (value == null) {
    return 'Not recorded';
  }
  final localTime = value.toLocal();
  final hour = localTime.hour.toString().padLeft(2, '0');
  final minute = localTime.minute.toString().padLeft(2, '0');
  return '${localTime.day}/${localTime.month}/${localTime.year} $hour:$minute';
}
