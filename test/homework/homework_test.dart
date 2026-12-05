// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';

void main() {
  final now = DateTime(2026, 12, 3, 10);
  Homework item({
    DateTime? deadline,
    HomeworkStatus status = HomeworkStatus.pending,
    String? type,
    String title = '虚拟作业 A',
  }) => Homework(
    id: 'sample-a',
    courseId: 'sample-course',
    courseName: '虚拟课程 A',
    title: title,
    status: status,
    deadline: deadline,
    type: type,
  );

  test('必做在第二个自然日深夜截止仍然重要且紧急', () {
    expect(
      item(deadline: DateTime(2026, 12, 5, 23, 59), type: '必做').sectionAt(now),
      HomeworkSection.important,
    );
  });
  test('第三个自然日深夜截止仍然紧急', () {
    expect(
      item(deadline: DateTime(2026, 12, 6, 23, 59)).sectionAt(now),
      HomeworkSection.urgent,
    );
    expect(
      item(deadline: DateTime(2026, 12, 7)).sectionAt(now),
      HomeworkSection.pending,
    );
  });
  test('过期一分钟和午夜截止不再归入紧急', () {
    expect(item(deadline: now).sectionAt(now), HomeworkSection.overdue);
    expect(
      item(deadline: DateTime(2026, 12, 3, 9, 59)).sectionAt(now),
      HomeworkSection.overdue,
    );
    expect(
      item(deadline: DateTime(2026, 12, 3)).sectionAt(now),
      HomeworkSection.overdue,
    );
  });
  test('提交状态优先于截止时间', () {
    expect(
      item(
        deadline: DateTime(2026, 12, 1),
        status: HomeworkStatus.submitted,
      ).sectionAt(now),
      HomeworkSection.submitted,
    );
    expect(
      item(
        deadline: DateTime(2026, 12, 1),
        status: HomeworkStatus.completed,
      ).sectionAt(now),
      HomeworkSection.completed,
    );
  });
  test('平台类型优先于标题推断且未知截止不推断紧急', () {
    expect(item(type: '选做', title: '必做示例').isRequired, isFalse);
    expect(item(title: '必做示例').isRequired, isTrue);
    expect(item(type: '必做').sectionAt(now), HomeworkSection.pending);
  });
  test('本地已处理不改变平台状态', () {
    final homework = item(deadline: DateTime(2026, 12, 4));
    expect(homework.sectionAt(now, handled: true), HomeworkSection.handled);
    expect(homework.status, HomeworkStatus.pending);
  });
}
