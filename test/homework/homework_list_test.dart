// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/page/homework/homework_list.dart';

void main() {
  testWidgets('修改紧急天数后列表重新分组', (tester) async {
    final item = Homework(
      id: 'virtual',
      courseId: 'virtual',
      courseName: '虚拟课程',
      title: '虚拟作业',
      status: HomeworkStatus.pending,
      deadline: DateTime(2026, 12, 10, 23),
    );
    Future<void> render(int days) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeworkList(
            items: [item],
            now: DateTime(2026, 12, 5),
            urgentDays: days,
          ),
        ),
      ),
    );
    await render(3);
    expect(find.text('其余未交 · 1'), findsOneWidget);
    await render(7);
    expect(find.text('紧急 · 1'), findsOneWidget);
    expect(find.text('其余未交 · 1'), findsNothing);
  });
  testWidgets('逾期默认隐藏，课程筛选和已逾期筛选生效', (tester) async {
    final items = [
      Homework(
        id: '1',
        courseId: 'a',
        courseName: '虚拟课程 A',
        title: '虚拟未交',
        status: HomeworkStatus.pending,
        deadline: DateTime(2026, 12, 4),
      ),
      Homework(
        id: '2',
        courseId: 'b',
        courseName: '虚拟课程 B',
        title: '虚拟待批',
        status: HomeworkStatus.submitted,
      ),
      Homework(
        id: '3',
        courseId: 'a',
        courseName: '虚拟课程 A',
        title: '虚拟过期',
        status: HomeworkStatus.pending,
        deadline: DateTime(2026, 12, 1),
      ),
    ];
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: Scaffold(
          body: HomeworkList(items: items, now: DateTime(2026, 12, 3)),
        ),
      ),
    );
    expect(find.text('虚拟未交'), findsOneWidget);
    expect(find.text('虚拟待批'), findsOneWidget);
    expect(find.text('虚拟过期'), findsNothing);
    await tester.tap(find.byKey(const Key('homework-course')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('虚拟课程 A').last);
    await tester.pumpAndSettle();
    expect(find.text('虚拟待批'), findsNothing);
    await tester.tap(find.byKey(const Key('homework-status')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('已逾期').last);
    await tester.pumpAndSettle();
    expect(find.text('虚拟过期'), findsOneWidget);
    expect(find.text('虚拟未交'), findsNothing);
  });
}
