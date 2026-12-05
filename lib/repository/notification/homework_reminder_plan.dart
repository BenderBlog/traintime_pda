// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';

class HomeworkReminderSettings {
  final bool enabled;
  final bool notifyWhenEmpty;
  final bool deadlineReminder;
  final int hour;
  final int minute;
  final int urgentDays;
  final int importantDays;
  const HomeworkReminderSettings({
    this.enabled = true,
    this.notifyWhenEmpty = false,
    this.deadlineReminder = true,
    this.hour = 10,
    this.minute = 0,
    this.urgentDays = 3,
    this.importantDays = 2,
  }) : assert(hour >= 0 && hour < 24),
       assert(minute >= 0 && minute < 60),
       assert(urgentDays >= 0 && urgentDays <= 30),
       assert(importantDays >= 0 && importantDays <= urgentDays);
}

enum HomeworkReminderKind { daily, deadline }

class HomeworkReminderPlan {
  final HomeworkReminderKind kind;
  final DateTime time;
  final String body;
  final String? itemKey;
  const HomeworkReminderPlan(this.kind, this.time, this.body, {this.itemKey});
}

List<HomeworkReminderPlan> planHomeworkReminders(
  List<Homework> items, {
  required DateTime now,
  int? days,
  HomeworkReminderSettings settings = const HomeworkReminderSettings(),
  bool Function(Homework)? isHandled,
}) {
  if (!settings.enabled || (days != null && days <= 0)) return [];
  final result = <HomeworkReminderPlan>[];
  final today = now.toLocal();
  final dates = <DateTime>{};
  final midnight = DateTime(today.year, today.month, today.day);
  if (days != null || settings.notifyWhenEmpty) {
    for (var day = 0; day < (days ?? 60); day++) {
      dates.add(DateTime(today.year, today.month, today.day + day));
    }
  }
  if (days == null) {
    for (final item in items) {
      if (item.status != HomeworkStatus.pending ||
          item.deadline == null ||
          (isHandled?.call(item) ?? false)) {
        continue;
      }
      final due = item.deadline!.toLocal();
      for (var offset = 0; offset <= settings.urgentDays; offset++) {
        final date = DateTime(due.year, due.month, due.day - offset);
        if (!date.isBefore(midnight)) dates.add(date);
      }
    }
  }
  for (final date in dates) {
    final time = DateTime(
      date.year,
      date.month,
      date.day,
      settings.hour,
      settings.minute,
    );
    if (!time.isAfter(now)) continue;
    var important = 0;
    var urgent = 0;
    for (final item in items) {
      final section = item.sectionAt(
        time,
        urgentDays: settings.urgentDays,
        importantDays: settings.importantDays,
        handled: isHandled?.call(item) ?? false,
      );
      if (section == HomeworkSection.important) important++;
      if (section == HomeworkSection.urgent) urgent++;
    }
    if (important + urgent > 0 || settings.notifyWhenEmpty) {
      result.add(
        HomeworkReminderPlan(
          HomeworkReminderKind.daily,
          time,
          important + urgent == 0
              ? t.homework.emptyDaily
              : t.homework.dailyCounts(important: important, urgent: urgent),
        ),
      );
    }
  }
  if (settings.deadlineReminder) {
    final end = days == null
        ? null
        : DateTime(today.year, today.month, today.day + days);
    for (final item in items) {
      if (!item.isRequired ||
          item.deadline == null ||
          item.status != HomeworkStatus.pending ||
          (isHandled?.call(item) ?? false)) {
        continue;
      }
      final due = item.deadline!.toLocal();
      final time = DateTime(
        due.year,
        due.month,
        due.day - 1,
        due.hour,
        due.minute,
        due.second,
      );
      if (!time.isAfter(now) || (end != null && !time.isBefore(end))) continue;
      result.add(
        HomeworkReminderPlan(
          HomeworkReminderKind.deadline,
          time,
          t.homework.dueTomorrow(course: item.courseName, title: item.title),
          itemKey: '${item.courseId}|${item.id}',
        ),
      );
    }
  }
  result.sort((a, b) => a.time.compareTo(b.time));
  return result;
}
