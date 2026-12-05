// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/repository/homework_parser.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';

void main() {
  test('混合有效行和截断行不能生成部分快照', () {
    const valid = '''
<li data="https://mooc1.chaoxing.com/mooc-ans/mooc2/work/task?workId=virtual">
<div class="right-content"><p class="overHidden2">虚拟作业</p>
<p class="status">未交</p></div></li>''';
    for (final rows in [
      '$valid<li>不完整的第二条作业',
      valid.replaceFirst('<p class="status">未交</p>', ''),
    ]) {
      expect(
        () => parseHomeworkList(
          '<div class="bottomList"><ul>$rows</ul></div>',
          courseId: 'sample',
          courseName: '虚拟课程',
        ),
        throwsFormatException,
      );
    }
  });
  test('不完整空容器不能当作无作业覆盖旧缓存', () {
    for (final source in [
      '<div class="bottomList"></div>',
      '<div class="bottomList"><ul><li>',
    ]) {
      expect(
        () => parseHomeworkList(source, courseId: 'sample', courseName: '虚拟课程'),
        throwsFormatException,
      );
    }
  });
  test('明确空状态需要匹配课程和全部作业筛选', () {
    const source = '''
<input id="courseId" value="sample"><input id="status" value="0">
<div class="task-list"><div class="has-content">
<div class="bottomList"></div><div class="null-data">暂无作业</div>
</div></div>''';
    expect(
      parseHomeworkList(source, courseId: 'sample', courseName: '虚拟课程'),
      isEmpty,
    );
    expect(
      () => parseHomeworkList(source, courseId: 'other', courseName: '其他课程'),
      throwsFormatException,
    );
  });
  test('解析实际观察结构但只使用虚拟数据，答题记录不覆盖状态', () {
    final result = parseHomeworkList(
      '''
<div class="bottomList"><ul>
<li data="https://mooc1.chaoxing.com/mooc-ans/mooc2/work/task?courseId=sample&amp;classId=demo&amp;workId=one&amp;answerId=draft">
<div class="right-content"><p class="overHidden2">虚拟作业一</p><p class="status">未交</p></div>
<div class="time notOver">剩余72小时</div></li>
<li data="https://mooc1.chaoxing.com/mooc-ans/mooc2/work/task?workId=two">
<div class="right-content"><p class="overHidden2">虚拟作业二</p><p class="status">待批阅</p></div></li>
</ul></div>''',
      courseId: 'sample|demo',
      courseName: '虚拟课程',
    );
    expect(result.length, 2);
    expect(result.first.id, 'one');
    expect(result.first.title, '虚拟作业一');
    expect(result.first.status, HomeworkStatus.pending);
    expect(result.first.deadline, isNull);
    expect(result.last.status, HomeworkStatus.submitted);
  });
  test('登录页不能解析为空作业覆盖缓存', () {
    expect(
      () => parseHomeworkList(
        '<html>登录</html>',
        courseId: 'sample',
        courseName: '虚拟课程',
      ),
      throwsFormatException,
    );
  });
}
