// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA Authors
// SPDX-License-Identifier: MPL-2.0

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:styled_widget/styled_widget.dart';
import 'package:watermeter/model/xidian_ids/class_attendance.dart';
import 'package:watermeter/page/class_attendance/class_attandance_card.dart';
import 'package:watermeter/page/class_attendance/class_attendance_state.dart';
import 'package:watermeter/page/class_attendance/class_attendance_table.dart';
import 'package:watermeter/page/public_widget/empty_list_view.dart';
import 'package:watermeter/page/public_widget/public_widget.dart';
import 'package:watermeter/page/public_widget/timeline_widget/timeline_title.dart';
import 'package:watermeter/page/public_widget/timeline_widget/timeline_widget.dart';
import 'package:watermeter/generated/translations.g.dart';

class ClassAttendanceView extends StatelessWidget {
  const ClassAttendanceView({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ClassAttendanceState(),
      child: Consumer<ClassAttendanceState>(
        builder: (context, state, _) {
          final bool useTableView = MediaQuery.of(context).size.width > 800;

          return Scaffold(
            appBar: AppBar(
              title: Text(context.t.classAttendance.title),
              actions: [
                if (state.state == ClassAttendanceFetchState.ok ||
                    state.state == ClassAttendanceFetchState.empty)
                  IconButton(
                    icon: const Icon(Icons.replay_outlined),
                    onPressed: () => state.refreshData(),
                  ),
              ],
            ),
            body: Builder(
              builder: (context) {
                switch (state.state) {
                  case ClassAttendanceFetchState.fetching:
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: 16),
                          Text(context.t.classAttendance.longLoad),
                        ],
                      ),
                    );
                  case ClassAttendanceFetchState.error:
                    return ReloadWidget(
                      function: () => state.refreshData(),
                      errorStatus: state.error,
                      stackTrace: state.stackTrace,
                    );
                  case ClassAttendanceFetchState.empty:
                    return EmptyListView(
                      text: context.t.classAttendance.noData,
                      type: EmptyListViewType.rolling,
                    );
                  case ClassAttendanceFetchState.ok:
                    if (useTableView) {
                      return ClassAttendanceTable(
                        courses: state.courses,
                        classTimes: state.classTimes,
                        onRefresh: state.refreshData,
                      );
                    }
                    return _buildCardView(context, state);
                }
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildCardView(BuildContext context, ClassAttendanceState state) {
    final normalizedTimes = <String, int>{};
    for (final entry in state.classTimes.entries) {
      final name = entry.key.replaceAll('（', '(').replaceAll('）', ')');
      if (name.isNotEmpty) normalizedTimes[name] ??= entry.value;
    }

    final courseCards = state.courses.map((classAttendance) {
      final name = classAttendance.courseName;
      int? times;
      if (name.isNotEmpty) {
        final key = name.replaceAll('（', '(').replaceAll('）', ')');
        times = state.classTimes[name] ?? normalizedTimes[key];
        if (times == null) {
          final match = normalizedTimes.keys.firstWhere(
            (str) => str.contains(key) || key.contains(str),
            orElse: () => "",
          );
          times = normalizedTimes[match];
        }
      }
      return CourseCard(course: classAttendance, totalTimes: times);
    }).toList();

    final warningCourses = courseCards.toList()
      ..retainWhere(
        (e) => e.course.attendanceStatus == AttendanceStatus.warning,
      );
    final ineligibleCourses = courseCards.toList()
      ..retainWhere(
        (e) => e.course.attendanceStatus == AttendanceStatus.ineligible,
      );
    final eligibleCourses = courseCards.toList()
      ..retainWhere(
        (e) => e.course.attendanceStatus == AttendanceStatus.eligible,
      );
    final unknownCourses = courseCards.toList()
      ..retainWhere(
        (e) => e.course.attendanceStatus == AttendanceStatus.unknown,
      );

    return RefreshIndicator(
      onRefresh: state.refreshData,
      child: TimelineWidget(
        isTitle: [
          if (ineligibleCourses.isNotEmpty) ...[true, false],
          if (warningCourses.isNotEmpty) ...[true, false],
          if (eligibleCourses.isNotEmpty) ...[true, false],
          if (unknownCourses.isNotEmpty) ...[true, false],
        ],
        children: [
          if (ineligibleCourses.isNotEmpty) ...[
            TimelineTitle(
              title: context.t.classAttendance.courseState.ineligible,
            ),
            ineligibleCourses.toColumn(),
          ],
          if (warningCourses.isNotEmpty) ...[
            TimelineTitle(title: context.t.classAttendance.courseState.warning),
            warningCourses.toColumn(),
          ],
          if (eligibleCourses.isNotEmpty) ...[
            TimelineTitle(
              title: context.t.classAttendance.courseState.eligible,
            ),
            eligibleCourses.toColumn(),
          ],
          if (unknownCourses.isNotEmpty) ...[
            TimelineTitle(title: context.t.classAttendance.courseState.unknown),
            unknownCourses.toColumn(),
          ],
        ],
      ),
    );
  }
}
