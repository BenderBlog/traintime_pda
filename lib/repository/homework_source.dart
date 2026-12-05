// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:html/parser.dart' as html;
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/homework_parser.dart';

class HomeworkSnapshot {
  final String semester;
  final List<Homework> items;
  const HomeworkSnapshot(this.semester, this.items);
}

// Only the read routes observed in the platform's own navigation are allowed.
void validateHomeworkReadUri(Uri uri) {
  const routes = {
    'fycourse.fanya.chaoxing.com': {
      '/courselist/study',
      '/courselist/opencoursenewfy',
    },
    'mooc2-ans.chaoxing.com': {'/mooc2-ans/mycourse/stu'},
    'mooc1.chaoxing.com': {
      '/mooc2/work/list',
      '/work/getAllWork',
      '/mooc-ans/work/getAllWork',
      '/mycourse/studentcourse',
      '/mooc-ans/mycourse/studentcourse',
      '/mycourse/transfer',
      '/mooc-ans/mycourse/transfer',
    },
  };
  if (uri.scheme != 'https' ||
      uri.userInfo.isNotEmpty ||
      (uri.hasPort && uri.port != 443) ||
      !(routes[uri.host]?.contains(uri.path) ?? false)) {
    throw const FormatException('作业接口不是已验证的只读地址');
  }
}

class HomeworkSource {
  final Future<String> Function(Uri) read;
  const HomeworkSource({required this.read});

  Future<String> _read(Uri uri) {
    validateHomeworkReadUri(uri);
    return read(uri);
  }

  Future<HomeworkSnapshot> load() async {
    final catalogUri = Uri.https(
      'fycourse.fanya.chaoxing.com',
      '/courselist/study',
      {'v': '1'},
    );
    final document = html.parse(await _read(catalogUri));
    var semester = document
        .querySelector('#yearList option[selected]')
        ?.attributes['value']
        ?.trim();
    if (semester == null || semester.isEmpty) {
      final selected = document.querySelector('#selectdd .zse_p')?.text.trim();
      semester = document
          .querySelectorAll('#selectdd a')
          .where((e) => e.text.trim() == selected)
          .firstOrNull
          ?.attributes['semesternum']
          ?.trim();
    }
    if (semester == null || semester.isEmpty || semester == '0') {
      throw const FormatException('无法确认智课当前学期');
    }
    final courses = document.querySelectorAll(
      'div.myde_course_item, li.zmy_item',
    );
    // An unfamiliar/empty response must not erase a previously valid cache.
    if (courses.isEmpty) throw const FormatException('未读取到当前学期课程');
    final seen = <String>{};
    final result = <Homework>[];
    for (final course in courses) {
      final link = course.querySelector(
        'div.myde_course_pic a[href], a.zmy_pic[href]',
      );
      final href = link?.attributes['href'];
      if (href == null) throw const FormatException('课程入口缺失');
      final uri = catalogUri.resolve(href);
      final courseId = uri.queryParameters['courseId'];
      final classId = uri.queryParameters['clazzId'];
      final name =
          (course.attributes['cname'] ??
                  course
                      .querySelector('dl.myde_course_dl > dt, dl.zmy_info > dt')
                      ?.text
                      .replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), '') ??
                  '')
              .trim();
      if (courseId == null || classId == null || name.isEmpty) {
        throw const FormatException('课程标识或名称缺失');
      }
      if (!seen.add('$courseId|$classId')) continue;
      final page = html.parse(await _read(uri));
      String field(String id) {
        final value = page.getElementById(id)?.attributes['value'];
        if (value == null || value.isEmpty) {
          throw const FormatException('课程读取参数缺失，请重新同步');
        }
        return value;
      }

      if (field('courseid') != courseId || field('clazzid') != classId) {
        throw const FormatException('课程页面与请求不一致');
      }
      final listUrl = page
          .querySelector('li[dataname="zy"] a[data-url]')
          ?.attributes['data-url'];
      if (listUrl == null) throw const FormatException('课程作业入口缺失');
      final common = {
        'courseId': courseId,
        'classId': classId,
        'cpi': field('cpi'),
        'ut': 's',
      };
      final modernUri = uri
          .resolve(listUrl)
          .replace(
            queryParameters: {
              ...common,
              't': field('t'),
              'stuenc': field('enc'),
              'enc': field('workEnc'),
            },
          );
      final modern = parseHomeworkList(
        await _read(modernUri),
        courseId: courseId,
        courseName: name,
      );
      if (modern.isEmpty) continue;
      final legacyUri = Uri.https('mooc1.chaoxing.com', '/work/getAllWork', {
        ...common,
        'isdisplaytable': '2',
        'openc': field('openc'),
        'enc': field('oldenc'),
      });
      final legacy = parseLegacyHomeworkDates(await _read(legacyUri));
      // Modern entries determine membership and status. Extra legacy entries
      // must not block a complete match of the current list.
      if (modern.any((item) => !legacy.containsKey(item.id))) {
        throw const FormatException('两版作业列表不一致，请稍后重试');
      }
      for (final item in modern) {
        final dates = legacy[item.id]!;
        result.add(Homework.fromJson({...item.toJson(), ...dates}));
      }
    }
    return HomeworkSnapshot(semester, result);
  }
}

Map<String, Map<String, dynamic>> parseLegacyHomeworkDates(String source) {
  final list = html.parse(source).querySelector('.ulDiv');
  if (list == null) throw const FormatException('无法识别完整时间列表');
  final result = <String, Map<String, dynamic>>{};
  for (final row in list.querySelectorAll('ul > li')) {
    final title = row.querySelector('.titTxt a[title]');
    final id =
        title?.attributes['data'] ??
        Uri.tryParse(
          title?.attributes['href'] ?? '',
        )?.queryParameters['workId'];
    if (id == null || id.isEmpty || result.containsKey(id)) {
      throw const FormatException('完整时间列表标识缺失或重复');
    }
    String? date(String label) {
      final text = row
          .querySelectorAll('.titTxt > .pt5')
          .where((e) => e.text.trim().startsWith(label))
          .firstOrNull
          ?.text;
      if (text == null) return null;
      final match = RegExp(
        r'(\d{4})-(\d{2})-(\d{2})\s+(\d{2}):(\d{2})',
      ).firstMatch(text);
      if (match == null) return null;
      final parts = [for (var i = 1; i <= 5; i++) int.parse(match.group(i)!)];
      // Platform dates use China standard time, independently of the device timezone.
      final value = DateTime.tryParse(
        '${match.group(1)}-${match.group(2)}-${match.group(3)}T${match.group(4)}:${match.group(5)}:00+08:00',
      );
      final wall = value?.add(const Duration(hours: 8));
      if (wall == null ||
          wall.year != parts[0] ||
          wall.month != parts[1] ||
          wall.day != parts[2] ||
          wall.hour != parts[3] ||
          wall.minute != parts[4]) {
        throw const FormatException('作业时间格式无效');
      }
      return value!.toIso8601String();
    }

    final score = row.querySelector('.titOper > span.fl')?.text.trim();
    result[id] = {
      'assignedAt': date('开始时间'),
      'deadline': date('截止时间'),
      if (score != null && score.isNotEmpty) 'score': score,
    };
  }
  return result;
}
