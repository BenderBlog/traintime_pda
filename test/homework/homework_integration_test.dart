// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/page/homework/homework_detail.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const item = Homework(
    id: 'sample',
    courseId: 'course',
    courseName: '虚拟课程',
    title: '虚拟详情',
    status: HomeworkStatus.pending,
    description: '虚拟提交说明',
    score: '88',
  );
  testWidgets('详情展示平台状态并支持只保存在本机的处理标记', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final controller = HomeworkController(
      prefs: await SharedPreferences.getInstance(),
      account: 'virtual',
      semester: 'sample',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(splashFactory: NoSplash.splashFactory),
        home: HomeworkDetail(item: item, controller: controller),
      ),
    );
    expect(find.text('虚拟详情'), findsOneWidget);
    expect(find.text('未交'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('本地已处理'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('本地已处理'));
    await tester.pumpAndSettle();
    expect(controller.isHandled(item), isTrue);
    expect(item.status, HomeworkStatus.pending);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
  test('控制器销毁后到达的远端结果不能写入缓存或安排通知', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final response = Completer<List<Homework>>();
    var notified = false;
    final controller = HomeworkController(
      prefs: prefs,
      account: 'virtual',
      semester: 'sample',
      fetch: () => response.future,
      updateNotifications: (_, _) async {
        notified = true;
      },
    );
    final pending = controller.refresh();
    controller.dispose();
    response.complete([item]);
    await pending;
    expect(controller.store.read(), isNull);
    expect(notified, isFalse);
  });
}
