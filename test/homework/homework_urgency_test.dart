import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/homework_settings_store.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';

void main() {
  test('损坏阈值回退但保留通知关闭和提醒时间', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = HomeworkSettingsStore(prefs, 'virtual');
    await prefs.setString(
      store.key,
      jsonEncode({
        'enabled': false,
        'notifyWhenEmpty': false,
        'deadlineReminder': false,
        'hour': 18,
        'minute': 30,
        'urgentDays': -1,
        'importantDays': 99,
      }),
    );
    expect(store.read().urgentDays, 3);
    expect(store.read().importantDays, 2);
    expect(store.read().enabled, false);
    expect(store.read().hour, 18);
  });
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 12, 5, 9);
  final item = Homework(
    id: 'fake',
    courseId: 'fake',
    courseName: '虚拟课程',
    title: '虚拟作业',
    type: '必做',
    status: HomeworkStatus.pending,
    deadline: DateTime(2026, 12, 10, 23),
  );

  test('自定义阈值同时影响分类和每日提醒，覆盖超过默认三天的日期', () {
    expect(item.sectionAt(now), HomeworkSection.pending);
    expect(
      item.sectionAt(now, urgentDays: 7, importantDays: 5),
      HomeworkSection.important,
    );
    expect(
      item.sectionAt(now, urgentDays: 7, importantDays: 2),
      HomeworkSection.urgent,
    );
    final plans = planHomeworkReminders(
      [item],
      now: now,
      settings: const HomeworkReminderSettings(
        urgentDays: 7,
        importantDays: 5,
        deadlineReminder: false,
      ),
    );
    expect(plans.first.time, DateTime(2026, 12, 5, 10));
    expect(plans.first.body, '重要且紧急 1 项，紧急 0 项');
    expect(plans.length, 6);
    expect(
      item.sectionAt(item.deadline!, urgentDays: 7, importantDays: 5),
      HomeworkSection.overdue,
    );
    expect(
      item.sectionAt(now, handled: true, urgentDays: 7, importantDays: 5),
      HomeworkSection.handled,
    );
  });

  test('保存阈值重新排程，跨实例恢复，旧设置兼容且不重新开启通知', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = HomeworkSettingsStore(prefs, 'virtual');
    await prefs.setString(
      store.key,
      jsonEncode({
        'enabled': false,
        'notifyWhenEmpty': false,
        'deadlineReminder': false,
        'hour': 18,
        'minute': 30,
      }),
    );
    expect(store.read().urgentDays, 3);
    expect(store.read().importantDays, 2);
    expect(store.read().enabled, false);
    var calls = 0;
    final controller = HomeworkController(
      prefs: prefs,
      account: 'virtual',
      semester: 'fake',
      updateNotifications: (c, _) async {
        calls++;
        expect(c.settings.urgentDays, 7);
      },
    );
    await controller.saveSettings(
      const HomeworkReminderSettings(
        enabled: false,
        urgentDays: 7,
        importantDays: 4,
      ),
    );
    expect(calls, 1);
    expect(store.read().urgentDays, 7);
    expect(store.read().importantDays, 4);
    expect(store.read().enabled, false);
    controller.dispose();
  });
}
