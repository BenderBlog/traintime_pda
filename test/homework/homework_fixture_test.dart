// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';

void main() {
  test('56 条完全虚拟数据的状态分布与分类', () {
    final data =
        (jsonDecode(
                  File('test/fixtures/homework/sample.json').readAsStringSync(),
                )
                as List)
            .map((e) => Homework.fromJson(e as Map<String, dynamic>))
            .toList();
    final counts = <HomeworkSection, int>{};
    for (final item in data) {
      final section = item.sectionAt(DateTime(2026, 12, 3, 10));
      counts[section] = (counts[section] ?? 0) + 1;
    }
    expect(data.length, 56);
    expect(counts, {
      HomeworkSection.important: 1,
      HomeworkSection.urgent: 1,
      HomeworkSection.pending: 6,
      HomeworkSection.overdue: 18,
      HomeworkSection.submitted: 20,
      HomeworkSection.completed: 10,
    });
    expect(
      Homework.fromJson(data.first.toJson()).deadline,
      DateTime(2026, 12, 5, 23),
    );
  });
}
