// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:synchronized/synchronized.dart';

class NotificationScheduleGuard {
  static final _lock = Lock();
  static Future<void> run({
    required int id,
    required int limit,
    required Future<List<int>> Function() pendingIds,
    required Future<void> Function() schedule,
  }) => _lock.synchronized(() async {
    final pending = await pendingIds();
    if (pending.length >= limit && !pending.contains(id)) {
      throw StateError('系统通知容量不足，请打开应用续排');
    }
    await schedule();
  });
}
