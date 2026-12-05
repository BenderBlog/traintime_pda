// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:synchronized/synchronized.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/notification/notification_service.dart';
import 'package:watermeter/repository/notification/course_reminder_service.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';
import 'package:watermeter/repository/preference.dart' as preference;
import 'package:watermeter/routing/routes.dart';

class HomeworkReminderService extends NotificationService {
  static final instance = HomeworkReminderService._();
  final _lock = Lock();
  static const firstId = 120000000;
  static const lastId = 120010000;
  @visibleForTesting
  HomeworkReminderService.forTesting() : this._();
  @protected
  bool get supported => Platform.isAndroid || Platform.isIOS;
  @protected
  bool get isAndroid => Platform.isAndroid;
  @protected
  bool get isIOS => Platform.isIOS;
  HomeworkReminderService._()
    : super(
        androidNotificationDetails: AndroidNotificationDetails(
          'homework_reminder',
          t.homework.reminderTitle,
          channelDescription: t.homework.channelDescription,
        ),
        darwinNotificationDetails: const DarwinNotificationDetails(),
      );
  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    String? payload,
  }) async {
    if (!isAndroid) {
      return super.scheduleNotification(
        id: id,
        title: title,
        body: body,
        scheduledTime: scheduledTime,
        payload: payload,
      );
    }
    if (!isInitialized) throw StateError(t.homework.notInitialized);
    final exact = await checkExactAlarmPermission();
    await scheduleWithinCapacity(
      id,
      () => flutterLocalNotificationsPlugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(scheduledTime, tz.local),
        notificationDetails: NotificationDetails(
          android: androidNotificationDetails,
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      ),
    );
  }

  // The existing course service handles cold launches and forwards our payload.
  // Handling it here too would push the same route twice at startup.
  @override
  Future<void> handleAppLaunchFromNotification() async {}
  @override
  void handleNotificationTap(NotificationResponse response) {
    if (response.payload != 'homework_reminder') {
      CourseReminderService().handleNotificationTap(response);
      return;
    }
    preference.debuggerKey.currentState?.push(
      Routes.resolveRoute(Routes.homework),
    );
  }

  Future<void> cancelHomeworkNotifications() => _lock.synchronized(_cancel);
  @override
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    if (!isInitialized) throw StateError(t.homework.notInitialized);
    // Cancellation and quota checks must not interpret a failed query as empty.
    return flutterLocalNotificationsPlugin.pendingNotificationRequests();
  }

  Future<void> _cancel() async {
    if (!supported) return;
    await initialize();
    for (final item in await getPendingNotifications()) {
      if (item.id >= firstId && item.id < lastId) {
        await cancelNotification(item.id);
      }
    }
  }

  Future<void> update(
    HomeworkController controller,
    List<Homework> added,
  ) => _lock.synchronized(() async {
    if (!supported) return;
    if (!controller.isActive) return;
    controller.reminderNotice = null;
    await _cancel();
    if (!controller.isActive) return;
    if (!controller.settings.enabled || controller.syncedAt == null) return;
    if (!await checkNotificationPermission()) {
      throw StateError(t.homework.permissionDenied);
    }
    if (!controller.isActive) return;
    final plans = planHomeworkReminders(
      controller.items,
      now: DateTime.now(),
      settings: controller.settings,
      isHandled: controller.isHandled,
    );
    // Bound scheduled notifications to leave room for existing course reminders on iOS.
    var id = firstId;
    final capacity = isIOS
        ? (60 - (await getPendingNotifications()).length).clamp(0, 60)
        : (400 - (await getPendingNotifications()).length).clamp(0, 400);
    final notices = <String>[];
    if (plans.length > capacity) {
      notices.add(t.homework.capacityNotice(count: capacity));
    }
    if (isAndroid && !await checkExactAlarmPermission()) {
      notices.add(t.homework.inexactNotice);
    }
    controller.reminderNotice = notices.isEmpty ? null : notices.join('\n');
    for (final plan in plans.take(capacity)) {
      if (!controller.isActive) {
        await _cancel();
        return;
      }
      await scheduleNotification(
        id: id++,
        title: t.homework.reminderTitle,
        body: plan.body,
        scheduledTime: plan.time,
        payload: 'homework_reminder',
      );
    }
    for (final item in added) {
      if (!controller.isActive) {
        await _cancel();
        return;
      }
      if (controller.isHandled(item) ||
          item.sectionAt(DateTime.now()) == HomeworkSection.overdue) {
        continue;
      }
      await sendImmediateNotification(
        id: firstId + 9000 + (id++ % 1000),
        title: t.homework.newAssignment,
        body: t.homework.newAssignmentBody(
          course: item.courseName,
          title: item.title,
          deadline: item.deadline?.toLocal().toString() ?? t.homework.unknown,
        ),
        payload: 'homework_reminder',
      );
    }
    if (!controller.isActive) await _cancel();
  });
}
