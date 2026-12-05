// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';
import 'package:watermeter/repository/notification/homework_reminder_service.dart';

class FakeReminderService extends HomeworkReminderService {
  FakeReminderService() : super.forTesting();
  final permissionEntered = Completer<void>();
  final permission = Completer<bool>();
  final scheduled = <int>[];
  bool ios = false;
  final otherNotifications = <PendingNotificationRequest>[];
  @override
  bool get isIOS => ios;
  Completer<void>? scheduleEntered;
  Completer<void>? scheduleRelease;
  @override
  bool get supported => true;
  @override
  Future<void> initialize({String? timeZone}) async {}
  @override
  Future<List<PendingNotificationRequest>> getPendingNotifications() async => [
    ...otherNotifications,
    ...scheduled.map((id) => PendingNotificationRequest(id, '', '', '')),
  ];
  @override
  Future<void> cancelNotification(int id) async => scheduled.remove(id);
  @override
  Future<bool> checkNotificationPermission() {
    permissionEntered.complete();
    return permission.future;
  }

  @override
  Future<void> scheduleNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledTime,
    String? payload,
  }) async {
    scheduled.add(id);
    if (scheduleEntered != null && !scheduleEntered!.isCompleted) {
      scheduleEntered!.complete();
      await scheduleRelease!.future;
    }
  }
}

class AndroidReminderService extends HomeworkReminderService {
  AndroidReminderService() : super.forTesting() {
    initialized = true;
  }
  @override
  bool get isAndroid => true;
  @override
  bool get supported => true;
  @override
  Future<bool> checkExactAlarmPermission() async => false;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('无法读取系统待发通知时不能把取消操作报告为成功', () async {
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          throw PlatformException(code: 'virtual_pending_failure');
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    await expectLater(
      AndroidReminderService().cancelHomeworkNotifications(),
      throwsA(isA<PlatformException>()),
    );
  });
  test('Android拒绝精确闹钟时仍安排非精确作业提醒', () async {
    tz.initializeTimeZones();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    await AndroidReminderService().scheduleNotification(
      id: 120000001,
      title: '虚拟提醒',
      body: '虚拟作业',
      scheduledTime: DateTime.now().add(const Duration(days: 1)),
    );
    final request = calls.singleWhere((c) => c.method == 'zonedSchedule');
    expect(
      request.arguments['platformSpecifics']['scheduleMode'],
      'inexactAllowWhileIdle',
    );
  });
  Future<HomeworkController> controller() async {
    SharedPreferences.setMockInitialValues({});
    return HomeworkController(
        prefs: await SharedPreferences.getInstance(),
        account: 'virtual',
        semester: 'sample',
      )
      ..syncedAt = DateTime.now()
      ..settings = const HomeworkReminderSettings(notifyWhenEmpty: true);
  }

  test('iOS剩余容量不足时保留课表通知并提示未排完', () async {
    final service = FakeReminderService()..ios = true;
    service.otherNotifications.addAll(
      List.generate(59, (i) => PendingNotificationRequest(i, '虚拟课表', '', '')),
    );
    final current = await controller();
    final update = service.update(current, []);
    await service.permissionEntered.future;
    service.permission.complete(true);
    await update;
    expect(service.scheduled, hasLength(1));
    expect(service.otherNotifications, hasLength(59));
    expect(current.reminderNotice, contains('容量'));
  });

  test('等待权限期间切换账号后不能继续排程', () async {
    final service = FakeReminderService();
    final old = await controller();
    final update = service.update(old, []);
    await service.permissionEntered.future;
    old.dispose();
    service.permission.complete(true);
    await update;
    expect(service.scheduled, isEmpty);
  });
  test('排程期间切换账号会撤销已经安排的旧通知', () async {
    final service = FakeReminderService()
      ..scheduleEntered = Completer<void>()
      ..scheduleRelease = Completer<void>();
    final old = await controller();
    final update = service.update(old, []);
    await service.permissionEntered.future;
    service.permission.complete(true);
    await service.scheduleEntered!.future;
    old.dispose();
    service.scheduleRelease!.complete();
    await update;
    expect(service.scheduled, isEmpty);
  });
}
