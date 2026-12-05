// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/homework_source.dart';

const catalog = '''
<select id="yearList"><option selected value="virtual-term">虚拟学期</option></select>
<div class="myde_course_item" cname="虚拟课程">
<div class="myde_course_pic"><a href="https://fycourse.fanya.chaoxing.com/courselist/opencoursenewfy?courseId=c1&amp;clazzId=g1&amp;cpi=p1&amp;ckenc=virtual">课程</a></div>
</div>''';
const course = '''
<li dataname="zy"><a data-url="https://mooc1.chaoxing.com/mooc2/work/list">作业</a></li>
<input id="courseid" value="c1"><input id="clazzid" value="g1">
<input id="cpi" value="p1"><input id="enc" value="virtual-student">
<input id="workEnc" value="virtual-work"><input id="oldenc" value="virtual-old">
<input id="openc" value="virtual-open"><input id="t" value="1">
''';
const modern = '''<div class="bottomList"><ul>
<li data="https://mooc1.chaoxing.com/mooc-ans/mooc2/work/task?workId=w1">
<div class="right-content"><p class="overHidden2">虚拟必做作业</p><p class="status">未交</p></div>
</li></ul></div>''';
const legacy = '''<div class="ulDiv"><ul class="clearfix"><li>
<div class="titTxt"><p><a class="inspectTask" data="w1" title="虚拟必做作业">标题</a></p>
<span class="pt5"><span>开始时间：</span>2026-12-01 10:00</span>
<span class="pt5"><span>截止时间：</span>2027-01-03 23:59</span>
<span class="pt5"><span>作业状态：</span><strong>待做</strong></span></div>
<div class="titOper"><span class="fl"></span></div></li></ul></div>''';

void main() {
  test('已验证的暂无作业页面返回空课程且不读取旧版列表', () async {
    final source = HomeworkSource(
      read: (uri) async => switch (uri.path) {
        '/courselist/study' => catalog,
        '/courselist/opencoursenewfy' => course,
        '/mooc2/work/list' =>
          '<div class="main task-list"><input id="courseId" value="c1"><input id="status" value="0"><div class="has-content"><div class="null-data">暂无作业</div></div></div>',
        _ => throw StateError('空课程不应继续读取'),
      },
    );
    expect((await source.load()).items, isEmpty);
  });
  test('旧版多出历史条目时仍以现代列表为准', () async {
    final extra = legacy.replaceFirst(
      '</ul>',
      '<li><div class="titTxt"><a data="historical" title="虚拟历史作业">历史作业</a></div></li></ul>',
    );
    final source = HomeworkSource(
      read: (uri) async => switch (uri.path) {
        '/courselist/study' => catalog,
        '/courselist/opencoursenewfy' => course,
        '/mooc2/work/list' => modern,
        '/work/getAllWork' => extra,
        _ => throw StateError('Unexpected read'),
      },
    );
    final result = await source.load();
    expect(result.items.map((item) => item.id), ['w1']);
    expect(result.items.single.deadline, DateTime.utc(2027, 1, 3, 15, 59));
  });
  test('从平台导航参数读取列表，按作业ID合并完整年份和跨年截止', () async {
    final requests = <Uri>[];
    final source = HomeworkSource(
      read: (uri) async {
        requests.add(uri);
        return switch (uri.path) {
          '/courselist/study' => catalog,
          '/courselist/opencoursenewfy' => course,
          '/mooc2/work/list' => modern,
          '/work/getAllWork' => legacy,
          _ => throw StateError('Unexpected read'),
        };
      },
    );
    final result = await source.load();
    expect(result.semester, 'virtual-term');
    expect(result.items.single.deadline, DateTime.utc(2027, 1, 3, 15, 59));
    expect(result.items.single.assignedAt, DateTime.utc(2026, 12, 1, 2));
    expect(result.items.single.status, HomeworkStatus.pending);
    expect(result.items.single.url, contains('/mooc-ans/mooc2/work/task'));
    expect(
      requests.any(
        (uri) =>
            uri.path.contains('/work/task') ||
            uri.path.contains('/work/dowork'),
      ),
      isFalse,
    );
    final request = requests.firstWhere((u) => u.path == '/mooc2/work/list');
    expect(request.queryParameters['enc'], 'virtual-work');
    expect(request.queryParameters['stuenc'], 'virtual-student');
    expect(
      requests
          .firstWhere((u) => u.path == '/work/getAllWork')
          .queryParameters['enc'],
      'virtual-old',
    );
  });
  test('旧版列表缺少同一作业时拒绝不完整快照', () async {
    final source = HomeworkSource(
      read: (uri) async => switch (uri.path) {
        '/courselist/study' => catalog,
        '/courselist/opencoursenewfy' => course,
        '/mooc2/work/list' => modern,
        _ => '<div class="ulDiv"><ul></ul></div>',
      },
    );
    await expectLater(source.load(), throwsFormatException);
  });
  test('不向外部域名或修改作业接口发送请求', () async {
    for (final value in [
      'https://example.com/read',
      'https://mooc1.chaoxing.com/mooc-ans/work/addStudentWorkNewWeb',
    ]) {
      expect(
        () => validateHomeworkReadUri(Uri.parse(value)),
        throwsFormatException,
      );
    }
  });
  test('登录页不能被当成无作业学期', () async {
    final source = HomeworkSource(read: (_) async => '<form>请登录</form>');
    await expectLater(source.load(), throwsFormatException);
  });
}
