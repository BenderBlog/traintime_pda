// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/repository/notification/notification_schedule_guard.dart';

void main() {
  test('课表与作业并发排程不能突破共享容量', () async {
    final ids = List.generate(58, (i) => i);
    final results = await Future.wait([
      for (final id in [100000001, 120000001, 100000002, 120000002])
        NotificationScheduleGuard.run(
          id: id,
          limit: 60,
          pendingIds: () async => List.of(ids),
          schedule: () async {
            await Future<void>.delayed(Duration.zero);
            ids.add(id);
          },
        ).then((_) => true, onError: (Object _) => false),
    ]);
    expect(ids, hasLength(60));
    expect(results.where((ok) => ok), hasLength(2));
    expect(ids.take(58), List.generate(58, (i) => i));
  });
  test('满容量仍可更新同一个通知而不会删除其他通知', () async {
    final ids = [1, 2];
    var updated = false;
    await NotificationScheduleGuard.run(
      id: 2,
      limit: 2,
      pendingIds: () async => ids,
      schedule: () async {
        updated = true;
      },
    );
    expect(updated, isTrue);
    expect(ids, [1, 2]);
  });
}
