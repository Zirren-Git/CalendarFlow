import 'dart:io';

import 'package:flow/cubits/alarm.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Whether the platform needs the user's permission before anything can be
/// posted, as opposed to only needing the app to be installed.
///
/// Android from 13 onwards will silently drop every notification until
/// `POST_NOTIFICATIONS` is granted, so the permission has to be asked for
/// rather than assumed. Everywhere else a notification appears as soon as one
/// is scheduled, which is why this is false for them.
bool needsNotificationPermission() =>
    !kIsWeb && Platform.isAndroid;

/// Asks for everything the app needs to actually deliver a reminder.
///
/// Two separate grants are involved on Android, and both matter:
///
/// * `POST_NOTIFICATIONS` decides whether the reminder is shown at all.
/// * Exact alarms decide whether it arrives at the time it was set for. Without
///   them Android may batch the alarm away, so a lesson reminder rings minutes
///   late or not at all. Only the first of these can reasonably be refused; the
///   second is about timing rather than privacy.
///
/// Returns whether the notification itself may be posted. A refusal is not an
/// error the app treats as broken: it is a user who would rather not be
/// interrupted, and the settings page keeps the way to change that open.
Future<bool> requestNotificationPermissions() async {
  if (!needsNotificationPermission()) return true;

  final android = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  if (android == null) return true;

  final granted = await android.requestNotificationsPermission() ?? false;

  // Asking for exact alarms after the notification grant keeps the two
  // dialogs from stacking on top of each other, and only asks when the user has
  // already agreed to be notified at all.
  if (granted) {
    await android.requestExactAlarmsPermission();
  }
  return granted;
}

/// Whether the user has already allowed notifications, without asking.
///
/// Used to tell the difference between "not granted yet" and "actively
/// refused", because the second deserves an offer to open the system settings
/// rather than another dialog that would only be refused again.
Future<bool> areNotificationsAllowed() async {
  if (!needsNotificationPermission()) return true;
  final android = flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  return await android?.areNotificationsEnabled() ?? true;
}