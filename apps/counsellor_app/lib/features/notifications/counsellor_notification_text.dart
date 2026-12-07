import 'package:mindcare_core/mindcare_core.dart';

bool isCounsellorNotification(AppNotification notification) {
  return notification.type == 'message' ||
      notification.type == 'alert' ||
      notification.type == 'session';
}

String counsellorNotificationTitle(AppNotification notification) {
  if (notification.type == 'alert') return 'Alert awaiting human review';
  if (notification.type == 'session') return 'Session update';
  return 'New support message';
}

String counsellorPushStatus(String status) {
  if (status == 'pending') return 'Device notification pending.';
  if (status == 'accepted') {
    return 'Accepted for device delivery; arrival is not confirmed.';
  }
  if (status == 'failed') {
    return 'Device delivery not confirmed. This in-app update is available.';
  }
  if (status == 'no_device') {
    return 'No device is registered. This in-app update is available.';
  }
  if (status == 'disabled') {
    return 'Device notifications are off. This in-app update is available.';
  }
  if (status == 'emulator') {
    return 'Device notifications are unavailable in this test build.';
  }
  if (status == 'outcome_unknown') {
    return 'The device delivery outcome is unknown.';
  }
  return 'Device delivery status is unavailable.';
}
