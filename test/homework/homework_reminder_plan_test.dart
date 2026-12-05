// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';

void main() {
  final now = DateTime(2026, 12, 3, 9);
  test('默认排程覆盖七天以后的已缓存作业截止时间', () {
    final item = Homework(
      id: 'future',
      courseId: 'virtual',
      courseName: '虚拟课程',
      title: '虚拟必做',
      type: '必做',
      status: HomeworkStatus.pending,
      deadline: DateTime(2027, 1, 3, 23),
    );
    final plans = planHomeworkReminders([item], now: now);
    expect(
      plans.where((p) => p.kind == HomeworkReminderKind.deadline).single.time,
      DateTime(2027, 1, 2, 23),
    );
    expect(plans.where((p) => p.kind == HomeworkReminderKind.daily).length, 4);
  });
  test('空摘要默认不提醒，用户选择后提醒，总开关优先', () {
    expect(planHomeworkReminders([], now: now, days: 1), isEmpty);
    expect(
      planHomeworkReminders(
        [],
        now: now,
        days: 1,
        settings: const HomeworkReminderSettings(notifyWhenEmpty: true),
      ).single.body,
      '今天没有紧急作业',
    );
    expect(
      planHomeworkReminders(
        [],
        now: now,
        days: 1,
        settings: const HomeworkReminderSettings(
          enabled: false,
          notifyWhenEmpty: true,
        ),
      ),
      isEmpty,
    );
  });
  test('按提醒当天分类，不重复安排过去时间或已处理作业', () {
    final item = Homework(
      id: 'a',
      courseId: 'course',
      courseName: '虚拟课程',
      title: '虚拟必做',
      type: '必做',
      status: HomeworkStatus.pending,
      deadline: DateTime(2026, 12, 5, 23),
    );
    final plans = planHomeworkReminders([item], now: now, days: 4);
    expect(plans.where((p) => p.kind == HomeworkReminderKind.daily).length, 3);
    expect(
      plans.where((p) => p.kind == HomeworkReminderKind.deadline).single.time,
      DateTime(2026, 12, 4, 23),
    );
    expect(
      planHomeworkReminders([item], now: now, days: 4, isHandled: (_) => true),
      isEmpty,
    );
    expect(
      planHomeworkReminders([item], now: DateTime(2026, 12, 6), days: 1),
      isEmpty,
    );
  });
  test('截止前提醒开关独立于每日摘要', () {
    final item = Homework(
      id: 'a',
      courseId: 'course',
      courseName: '虚拟课程',
      title: '虚拟必做',
      type: '必做',
      status: HomeworkStatus.pending,
      deadline: DateTime(2026, 12, 4, 23),
    );
    final plans = planHomeworkReminders(
      [item],
      now: now,
      days: 1,
      settings: const HomeworkReminderSettings(deadlineReminder: false),
    );
    expect(plans.length, 1);
    expect(plans.single.kind, HomeworkReminderKind.daily);
  });
}
