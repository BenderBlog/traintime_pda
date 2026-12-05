// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/homework_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('账号学期隔离且新增基线与已处理标记跨实例保留', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = HomeworkStore(
      prefs,
      account: 'virtual-user',
      semester: 'sample-term',
    );
    const first = Homework(
      id: 'one',
      courseId: 'course-a',
      courseName: '虚拟课程',
      title: '虚拟作业',
      status: HomeworkStatus.pending,
    );
    const second = Homework(
      id: 'two',
      courseId: 'course-a',
      courseName: '虚拟课程',
      title: '虚拟新增',
      status: HomeworkStatus.pending,
    );
    expect(await store.save([first], DateTime(2026, 12, 3)), isEmpty);
    await store.setHandled(first, true);
    final reopened = HomeworkStore(
      prefs,
      account: 'virtual-user',
      semester: 'sample-term',
    );
    expect(reopened.read()!.items.single.title, '虚拟作业');
    expect(reopened.isHandled(first), isTrue);
    expect(
      (await reopened.save([first, second], DateTime(2026, 12, 4))).single.id,
      'two',
    );
    expect(
      HomeworkStore(
        prefs,
        account: 'other-user',
        semester: 'sample-term',
      ).read(),
      isNull,
    );
    expect(
      HomeworkStore(
        prefs,
        account: 'virtual-user',
        semester: 'next-term',
      ).read(),
      isNull,
    );
  });
}
