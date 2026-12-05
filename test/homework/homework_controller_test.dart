// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/homework_source.dart';
import 'package:watermeter/repository/homework_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('同步冷却期内重复刷新不产生新请求', () async {
    SharedPreferences.setMockInitialValues({});
    var reads = 0;
    final controller = HomeworkController(
      prefs: await SharedPreferences.getInstance(),
      account: 'virtual',
      semester: 's',
      refreshInterval: const Duration(minutes: 1),
      fetch: () async {
        reads++;
        return [];
      },
    );
    await controller.refresh();
    await controller.refresh();
    expect(reads, 1);
    controller.dispose();
  });
  test('学期变化即使控制器尚未销毁也拒绝保存旧请求结果', () async {
    SharedPreferences.setMockInitialValues({});
    var current = true;
    final controller = HomeworkController(
      prefs: await SharedPreferences.getInstance(),
      account: 'virtual',
      semester: 's',
      isCurrent: () => current,
      fetch: () async {
        current = false;
        return [];
      },
    );
    await controller.refresh();
    expect(controller.store.read(), isNull);
    expect(controller.isActive, isFalse);
    controller.dispose();
  });
  test('以智课返回学期保存快照，重启恢复且不混入其他学期', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const item = Homework(
      id: 'v',
      courseId: 'c',
      courseName: '虚拟课程',
      title: '虚拟作业',
      status: HomeworkStatus.pending,
    );
    final controller = HomeworkController(
      prefs: prefs,
      account: 'virtual',
      semester: 'school-term',
      fetchSnapshot: () async =>
          const HomeworkSnapshot('learning-term', [item]),
    );
    await controller.refresh();
    expect(controller.items.single.id, 'v');
    expect(
      HomeworkStore(
        prefs,
        account: 'virtual',
        semester: 'learning-term',
      ).read()?.items.single.id,
      'v',
    );
    expect(
      HomeworkStore(prefs, account: 'virtual', semester: 'school-term').read(),
      isNull,
    );
    final restored = HomeworkController(
      prefs: prefs,
      account: 'virtual',
      semester: 'school-term',
    );
    expect(restored.items.single.id, 'v');
    final nextSemester = HomeworkController(
      prefs: prefs,
      account: 'virtual',
      semester: 'next-school-term',
    );
    expect(nextSemester.items, isEmpty);
    expect(nextSemester.syncedAt, isNull);
    controller.dispose();
    restored.dispose();
    nextSemester.dispose();
  });
  test('刷新失败保留缓存，处理标记不修改平台状态', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    var fail = false;
    final controller = HomeworkController(
      prefs: prefs,
      account: 'virtual',
      semester: 'sample',
      fetch: () async {
        if (fail) throw StateError('offline');
        return [
          Homework(
            id: 'a',
            courseId: 'c',
            courseName: '虚拟课程',
            title: '虚拟作业',
            status: HomeworkStatus.pending,
            deadline: DateTime(2030),
          ),
        ];
      },
    );
    await controller.refresh();
    expect(controller.items.length, 1);
    await controller.setHandled(controller.items.single, true);
    expect(controller.isHandled(controller.items.single), isTrue);
    fail = true;
    await controller.refresh();
    expect(controller.items.length, 1);
    expect(controller.items.single.status, HomeworkStatus.pending);
    expect(controller.error, isNotNull);
    expect(controller.loading, isFalse);
    controller.dispose();
  });
}
