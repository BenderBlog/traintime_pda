// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

// ignore_for_file: constant_identifier_names

import 'package:watermeter/generated/translations.g.dart';
import 'dart:io';
import 'dart:math';
import 'package:watermeter/model/xidian_ids/homework.dart';

import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:watermeter/model/xidian_ids/class_attendance.dart';
import 'package:watermeter/repository/logger.dart';
import 'package:watermeter/repository/ids_session/slider_captcha_client.dart';
import 'package:watermeter/repository/ids_session/ids_session.dart';

class LearningSession extends IDSSession {
  static const LOGIN_URL = "https://xdspoc.fanya.chaoxing.com/sso/xdspoc";
  static const COURSE_INFO_URL =
      "https://fycourse.fanya.chaoxing.com/courselist/study";
  static const COURSE_DATA_URL =
      "https://fycourse.fanya.chaoxing.com/courselist/studyCourseDatashow";
  static const COURSE_DETAIL_URL =
      "https://mobilelearn.chaoxing.com/v2/apis/signStat/getActiveList";

  static String userId = "";

  Future<Response<dynamic>> _fetchCoursePage() => dio.get(
    COURSE_INFO_URL,
    queryParameters: {"v": 1},
    options: Options(
      headers: {HttpHeaders.hostHeader: "fycourse.fanya.chaoxing.com"},
    ),
  );

  Future<void> loginLearningSession() async {
    log.info("[LearningSession][loginLearningSession] Logging in");
    final location = await checkAndLogin(
      target: LOGIN_URL,
      sliderCaptcha: (String cookieStr) =>
          SliderCaptchaClientProvider(cookie: cookieStr).solve(),
    );

    await followIDSRedirects(initialLocation: location, client: dio);
  }

  // Returns a list of ClassAttandanceDetail and Total and PageNum
  Future<List<ClassAttendanceDetail>> getAttendanceRecordDetail(
    ClassAttendance data,
    int page,
    int pageSize,
  ) async {
    if (data.courseId == null || data.clazzId == null) {
      return [];
    }

    Map<String, dynamic> jsonData = await dio
        .get(
          COURSE_DETAIL_URL,
          queryParameters: {
            "classId": data.clazzId,
            "courseId": data.courseId,
            "page": page,
            "pageSize": pageSize,
            "puid": "",
          },
        )
        .then((data) => data.data);

    // if (jsonData["result"] != 1) throw Exception(jsonData["msg"]);
    List<ClassAttendanceDetail> toReturn =
        (jsonData["data"]?["list"] as List<dynamic>?)
            ?.map((data) => ClassAttendanceDetail.fromJson(data))
            .toList() ??
        [];
    return toReturn;
  }

  Future<List<ClassAttendance>> getAttandanceRecord() async {
    await loginLearningSession();

    late Document doc;
    late String attendanceHtml;

    for (var attempt = 0; attempt < 2; attempt++) {
      log.info(
        "[LearningSession][getAttandanceRecord] Fetching class list info",
      );
      final coursePageResponse = await _fetchCoursePage();
      doc = parse(coursePageResponse.data?.toString() ?? "");
      var semester = doc
          .querySelector("#yearList option[selected]")
          ?.attributes["value"]
          ?.trim();
      if (semester == null || semester.isEmpty) {
        final selectedText = doc.querySelector("#selectdd .zse_p")?.text.trim();
        final selectedLink = doc
            .querySelectorAll("#selectdd a")
            .where((link) => link.text.trim() == selectedText)
            .firstOrNull;
        semester = selectedLink?.attributes["semesternum"]?.trim();
        if (selectedLink != null && selectedText == "全部课程") {
          semester ??= "0";
        }
      }
      if (semester == null || semester.isEmpty) {
        throw const FormatException("无法解析当前学期");
      }
      log.info(
        "[LearningSession][getAttandanceRecord] Fetching semester $semester",
      );

      log.info(
        "[LearningSession][getAttandanceRecord] "
        "Fetching class attendance table.",
      );
      final attendanceResponse = await dio.get(
        COURSE_DATA_URL,
        queryParameters: {"v": 1, "semesternum": semester},
        options: Options(
          headers: {
            HttpHeaders.hostHeader: "fycourse.fanya.chaoxing.com",
            HttpHeaders.refererHeader: COURSE_INFO_URL,
            "X-Requested-With": "XMLHttpRequest",
          },
        ),
      );
      attendanceHtml = attendanceResponse.data?.toString() ?? "";
      final hasAttendanceData =
          attendanceHtml.contains("课程名称") || attendanceHtml.contains("签到次数");
      if (!hasAttendanceData) {
        if (attempt == 1) {
          throw const LoginFailedException(msg: "课程系统登录失败：考勤接口未返回课程名称或签到次数");
        }
        log.info(
          "[LearningSession][getAttandanceRecord] "
          "Attendance request needs login",
        );
        await loginLearningSession();
        continue;
      }

      attendanceHtml = attendanceHtml.replaceAll(RegExp(r'\r|\n|\t'), "");
      break;
    }

    final items = doc.querySelectorAll('div.myde_course_item, li.zmy_item');

    final resultsClassInfo = <Map<String, String>>[];
    final seen = <String>{}; // 用 courseId|clazzId 去重

    for (final item in items) {
      final cnameAttr = (item.attributes['cname'] ?? '').trim();
      final dtText =
          item
              .querySelector('dl.myde_course_dl > dt, dl.zmy_info > dt')
              ?.text ??
          "";
      final courseNameFromDt = dtText
          .replaceAll(RegExp(r'\s*\(.*?\)\s*$'), '')
          .trim();
      final courseName = cnameAttr.isNotEmpty ? cnameAttr : courseNameFromDt;

      // dd[0]=老师 dd[1]=班级 dd[2]=开课时间
      final dds = item.querySelectorAll(
        'dl.myde_course_dl > dd, dl.zmy_info > dd',
      );
      final teacher = dds.isNotEmpty ? dds[0].text.trim() : '';
      final classNo = dds.length >= 2 ? dds[1].text.trim() : '';
      if (courseName.isEmpty || classNo.isEmpty) continue;
      // final startDate = dds.length >= 3
      //     ? extractDate(cleanText(dds[2].text))
      //     : '';

      // 从 href 解析：courseId/clazzId/cpi
      final href =
          item
              .querySelector('div.myde_course_pic a[href], a.zmy_pic[href]')
              ?.attributes['href'] ??
          '';
      String courseId = '';
      String clazzId = '';
      String cpi = '';

      if (href.isNotEmpty) {
        final uri = Uri.tryParse(
          href.startsWith('http') ? href : 'https://dummy$href',
        );
        if (uri != null) {
          courseId = (uri.queryParameters['courseId'] ?? '').trim();
          clazzId = (uri.queryParameters['clazzId'] ?? '').trim();
          cpi = (uri.queryParameters['cpi'] ?? '').trim();
        }
      }

      // 如果 href 里没有，兜底用 cid 当 courseId（很多情况下相同）
      if (courseId.isEmpty) courseId = (item.attributes['cid'] ?? '').trim();

      // 基本校验
      if (courseId.isEmpty || clazzId.isEmpty) continue;

      final key = '$courseId|$clazzId';
      if (!seen.add(key)) continue;

      resultsClassInfo.add({
        "courseId": courseId,
        "clazzId": clazzId,
        "cpi": cpi,
        "courseName": courseName,
        "teacher": teacher,
        "classNo": classNo,
        // "startDate": startDate,
      });
    }

    Document document = parse(attendanceHtml);
    List<ClassAttendance> results = [];

    Element? table = document.querySelector('table');

    if (table == null) {
      throw const FormatException("接口未返回数据表格");
    }

    List<Element> rows = table.querySelectorAll('tbody tr');
    for (var row in rows) {
      bool isWarning = row.classes.contains('redtr');
      List<Element> cells = row.querySelectorAll('td');
      if (cells.length < 17) {
        continue;
      }

      List<String> rowData = cells.map((td) => td.text.trim()).toList();
      final matchingCourses = resultsClassInfo
          .where(
            (data) =>
                data["courseName"] == rowData[0] &&
                data["classNo"] == rowData[1],
          )
          .toList();
      final data = matchingCourses.length == 1
          ? matchingCourses.single
          : <String, String>{};
      results.add(
        ClassAttendance(
          isWarning: isWarning,
          courseName: rowData[0],
          className: rowData[1],
          checkInCount: rowData[2],
          personalLeave: rowData[3],
          sickLeave: rowData[4],
          officialLeave: rowData[5],
          absenceCount: rowData[6],
          requiredCheckIn: rowData[7],
          attendanceRate: rowData[8],
          readCount: rowData[9],
          unreadCount: rowData[10],
          accessCount: rowData[11],
          taskProgress: rowData[12],
          homeworkProgress: rowData[13],
          examProgress: rowData[14],
          discussionCount: rowData[15],
          materialCount: rowData[16],
          courseId: data["courseId"],
          clazzId: data["clazzId"],
          cpi: data["cpi"],
        ),
      );
    }

    return results;
  }

  Future<HomeworkSnapshot> getHomework({
    required bool Function() isCurrent,
  }) async {
    void checkCurrent() {
      if (offline || !isCurrent()) {
        throw StateError(t.homework.scopeChanged);
      }
    }

    Future<String> read(Uri initial) async {
      var uri = initial;
      for (var hop = 0; hop < 10; hop++) {
        checkCurrent();
        _validateHomeworkReadUri(uri);
        await Future<void>.delayed(
          Duration(milliseconds: 250 + Random().nextInt(250)),
        );
        checkCurrent();
        final response = await dio.getUri<String>(
          uri,
          options: Options(
            responseType: ResponseType.plain,
            followRedirects: false,
          ),
        );
        checkCurrent();
        if (response.statusCode! >= 300) {
          final location = response.headers.value('location');
          if (location == null) {
            throw FormatException(t.homework.redirectMissing);
          }
          uri = uri.resolve(location);
          continue;
        }
        return response.data ?? '';
      }
      throw FormatException(t.homework.redirectLimit);
    }

    checkCurrent();
    await loginLearningSession();
    for (var attempt = 0; attempt < 3; attempt++) {
      checkCurrent();
      try {
        return await _loadHomeworkSnapshot(read);
      } catch (_) {
        checkCurrent();
        if (attempt == 2) rethrow;
        await Future<void>.delayed(
          Duration(
            milliseconds: 1000 * (1 << attempt) + Random().nextInt(1000),
          ),
        );
        checkCurrent();
        if (attempt == 1) await loginLearningSession();
      }
    }
    throw StateError(t.homework.syncError);
  }

  // Only the read routes observed in the platform's own navigation are allowed.
  static void _validateHomeworkReadUri(Uri uri) {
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
      throw FormatException(t.homework.invalidRoute);
    }
  }

  Future<HomeworkSnapshot> _loadHomeworkSnapshot(
    Future<String> Function(Uri) read,
  ) async {
    final catalogUri = Uri.https(
      'fycourse.fanya.chaoxing.com',
      '/courselist/study',
      {'v': '1'},
    );
    final document = parse(await read(catalogUri));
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
      throw FormatException(t.homework.semesterUnknown);
    }
    final courses = document.querySelectorAll(
      'div.myde_course_item, li.zmy_item',
    );
    // An unfamiliar/empty response must not erase a previously valid cache.
    if (courses.isEmpty) throw FormatException(t.homework.coursesMissing);
    final seen = <String>{};
    final result = <Homework>[];
    for (final course in courses) {
      final link = course.querySelector(
        'div.myde_course_pic a[href], a.zmy_pic[href]',
      );
      final href = link?.attributes['href'];
      if (href == null) throw FormatException(t.homework.courseLinkMissing);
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
        throw FormatException(t.homework.courseIdentityMissing);
      }
      if (!seen.add('$courseId|$classId')) continue;
      final page = parse(await read(uri));
      String field(String id) {
        final value = page.getElementById(id)?.attributes['value'];
        if (value == null || value.isEmpty) {
          throw FormatException(t.homework.courseParametersMissing);
        }
        return value;
      }

      if (field('courseid') != courseId || field('clazzid') != classId) {
        throw FormatException(t.homework.courseMismatch);
      }
      final listUrl = page
          .querySelector('li[dataname="zy"] a[data-url]')
          ?.attributes['data-url'];
      if (listUrl == null) {
        throw FormatException(t.homework.assignmentLinkMissing);
      }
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
      final modern = _parseHomeworkList(
        await read(modernUri),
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
      final legacy = _parseLegacyHomeworkDates(await read(legacyUri));
      // Modern entries determine membership and status. Extra legacy entries
      // must not block a complete match of the current list.
      if (modern.any((item) => !legacy.containsKey(item.id))) {
        throw FormatException(t.homework.listsMismatch);
      }
      for (final item in modern) {
        final dates = legacy[item.id]!;
        result.add(Homework.fromJson({...item.toJson(), ...dates}));
      }
    }
    return HomeworkSnapshot(semester, result);
  }

  static Map<String, Map<String, dynamic>> _parseLegacyHomeworkDates(
    String source,
  ) {
    final list = parse(source).querySelector('.ulDiv');
    if (list == null) throw FormatException(t.homework.datesUnrecognized);
    final result = <String, Map<String, dynamic>>{};
    for (final row in list.querySelectorAll('ul > li')) {
      final title = row.querySelector('.titTxt a[title]');
      final id =
          title?.attributes['data'] ??
          Uri.tryParse(
            title?.attributes['href'] ?? '',
          )?.queryParameters['workId'];
      if (id == null || id.isEmpty || result.containsKey(id)) {
        throw FormatException(t.homework.dateIdInvalid);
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
          throw FormatException(t.homework.dateInvalid);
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

  static List<Homework> _parseHomeworkList(
    String source, {
    required String courseId,
    required String courseName,
  }) {
    final document = parse(source);
    final list = document.querySelector('.bottomList');
    if (list == null || list.querySelectorAll('li').isEmpty) {
      final empty = document.querySelector(
        '.task-list .has-content .null-data',
      );
      if (empty?.text.trim() == '暂无作业' &&
          document.querySelector('#status')?.attributes['value'] == '0' &&
          document.querySelector('#courseId')?.attributes['value'] ==
              courseId) {
        return [];
      }
      throw FormatException(t.homework.listUnrecognized);
    }
    final result = <Homework>[];
    final seen = <String>{};
    for (final row in list.querySelectorAll('li')) {
      final uri = Uri.tryParse(row.attributes['data'] ?? '');
      final id = uri?.queryParameters['workId'];
      final title = row
          .querySelector('.right-content .overHidden2')
          ?.text
          .trim();
      final status = row.querySelector('.status')?.text.trim();
      if (id == null ||
          id.isEmpty ||
          title == null ||
          title.isEmpty ||
          status == null ||
          status.isEmpty) {
        throw FormatException(t.homework.itemIncomplete);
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
}
