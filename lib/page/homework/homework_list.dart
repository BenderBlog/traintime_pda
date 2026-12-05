// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';

const homeworkSectionLabels = {
  HomeworkSection.important: '重要且紧急',
  HomeworkSection.urgent: '紧急',
  HomeworkSection.pending: '其余未交',
  HomeworkSection.submitted: '待批阅',
  HomeworkSection.completed: '已完成',
  HomeworkSection.overdue: '已逾期',
  HomeworkSection.handled: '已处理',
  HomeworkSection.unknown: '状态未知',
};

class HomeworkList extends StatefulWidget {
  final List<Homework> items;
  final DateTime now;
  final int urgentDays;
  final int importantDays;
  final bool Function(Homework)? isHandled;
  final ValueChanged<Homework>? onOpen;
  const HomeworkList({
    super.key,
    required this.items,
    required this.now,
    this.urgentDays = 3,
    this.importantDays = 2,
    this.isHandled,
    this.onOpen,
  });
  @override
  State<HomeworkList> createState() => _HomeworkListState();
}

class _HomeworkListState extends State<HomeworkList> {
  String? _course;
  String _status = 'all';
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final courses = {
      for (final item in widget.items) item.courseId: item.courseName,
    };
    final selectedCourse = courses.containsKey(_course) ? _course : null;
    final groups = <HomeworkSection, List<Homework>>{};
    for (final item in widget.items) {
      if (selectedCourse != null && item.courseId != selectedCourse) continue;
      if (!item.title.toLowerCase().contains(_query.toLowerCase())) continue;
      final section = item.sectionAt(
        widget.now,
        urgentDays: widget.urgentDays,
        importantDays: widget.importantDays,
        handled: widget.isHandled?.call(item) ?? false,
      );
      if (_status == 'all' && section == HomeworkSection.overdue) continue;
      if (_status != 'all' && section.name != _status) continue;
      (groups[section] ??= []).add(item);
    }
    for (final items in groups.values) {
      items.sort((a, b) {
        if (a.deadline == null) {
          return b.deadline == null ? a.title.compareTo(b.title) : 1;
        }
        if (b.deadline == null) return -1;
        return a.deadline!.compareTo(b.deadline!);
      });
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          decoration: const InputDecoration(
            labelText: '搜索作业标题',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _query = value.trim()),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            DropdownButton<String>(
              key: const Key('homework-course'),
              value: selectedCourse,
              hint: const Text('全部课程'),
              items: [
                const DropdownMenuItem(value: null, child: Text('全部课程')),
                for (final course in courses.entries)
                  DropdownMenuItem(
                    value: course.key,
                    child: Text(course.value),
                  ),
              ],
              onChanged: (value) => setState(() => _course = value),
            ),
            DropdownButton<String>(
              key: const Key('homework-status'),
              value: _status,
              items: [
                const DropdownMenuItem(value: 'all', child: Text('全部（不含逾期）')),
                for (final section in homeworkSectionLabels.entries)
                  DropdownMenuItem(
                    value: section.key.name,
                    child: Text(section.value),
                  ),
              ],
              onChanged: (value) => setState(() => _status = value ?? 'all'),
            ),
          ],
        ),
        if (groups.isEmpty)
          const Padding(padding: EdgeInsets.all(24), child: Text('没有符合条件的作业')),
        for (final section in HomeworkSection.values)
          if (groups.containsKey(section)) ...[
            Padding(
              padding: const EdgeInsets.only(top: 20, bottom: 8),
              child: Text(
                '${homeworkSectionLabels[section]} · ${groups[section]!.length}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            for (final item in groups[section]!)
              Card(
                child: ListTile(
                  title: Text(item.title),
                  subtitle: Text(
                    '${item.courseName}\n布置：${item.assignedAt == null ? '未知' : DateFormat('yyyy-MM-dd HH:mm').format(item.assignedAt!.toLocal())}'
                    '\n截止：${item.deadline == null ? '未知' : DateFormat('yyyy-MM-dd HH:mm').format(item.deadline!.toLocal())}'
                    '${item.score == null ? '' : '\n得分：${item.score}'}',
                  ),
                  isThreeLine: true,
                  onTap: widget.onOpen == null
                      ? null
                      : () => widget.onOpen!(item),
                ),
              ),
          ],
      ],
    );
  }
}
