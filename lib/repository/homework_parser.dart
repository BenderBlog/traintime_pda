// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:html/parser.dart' as html;
import 'package:watermeter/model/xidian_ids/homework.dart';

List<Homework> parseHomeworkList(
  String source, {
  required String courseId,
  required String courseName,
}) {
  final document = html.parse(source);
  final list = document.querySelector('.bottomList');
  if (list == null || list.querySelectorAll('li').isEmpty) {
    final empty = document.querySelector('.task-list .has-content .null-data');
    if (empty?.text.trim() == '暂无作业' &&
        document.querySelector('#status')?.attributes['value'] == '0' &&
        document.querySelector('#courseId')?.attributes['value'] == courseId) {
      return [];
    }
    throw const FormatException('无法识别作业列表');
  }
  final result = <Homework>[];
  final seen = <String>{};
  for (final row in list.querySelectorAll('li')) {
    final uri = Uri.tryParse(row.attributes['data'] ?? '');
    final id = uri?.queryParameters['workId'];
    final title = row.querySelector('.right-content .overHidden2')?.text.trim();
    final status = row.querySelector('.status')?.text.trim();
    if (id == null ||
        id.isEmpty ||
        title == null ||
        title.isEmpty ||
        status == null ||
        status.isEmpty) {
      throw const FormatException('作业标识、标题或状态缺失');
    }
    if (!seen.add(id)) continue;
    result.add(
      Homework(
        id: id,
        courseId: courseId,
        courseName: courseName,
        title: title,
        url: uri.toString(),
        status: switch (status) {
          '未交' => HomeworkStatus.pending,
          '待批阅' => HomeworkStatus.submitted,
          '已完成' => HomeworkStatus.completed,
          _ => HomeworkStatus.unknown,
        },
      ),
    );
  }
  return result;
}
