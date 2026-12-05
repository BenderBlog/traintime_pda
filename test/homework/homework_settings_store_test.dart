// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/repository/homework_settings_store.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('提醒偏好跨实例保存并按账号隔离', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = HomeworkSettingsStore(prefs, 'virtual-a');
    await store.save(
      const HomeworkReminderSettings(
        enabled: false,
        notifyWhenEmpty: true,
        deadlineReminder: false,
        hour: 18,
        minute: 30,
      ),
    );
    final saved = HomeworkSettingsStore(prefs, 'virtual-a').read();
    expect(saved.enabled, isFalse);
    expect(saved.notifyWhenEmpty, isTrue);
    expect(saved.deadlineReminder, isFalse);
    expect(saved.hour, 18);
    expect(saved.minute, 30);
    expect(
      HomeworkSettingsStore(prefs, 'virtual-b').read().notifyWhenEmpty,
      isFalse,
    );
  });
}
