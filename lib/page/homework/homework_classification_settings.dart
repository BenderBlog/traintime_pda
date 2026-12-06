// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:material_ui/material_ui.dart';
import 'package:watermeter/generated/translations.g.dart';
import 'package:watermeter/model/xidian_ids/homework_settings.dart';

class HomeworkClassificationSettings extends StatelessWidget {
  final HomeworkSettings settings;
  final ValueChanged<HomeworkSettings> onChanged;
  final bool busy;
  const HomeworkClassificationSettings({
    super.key,
    required this.settings,
    required this.onChanged,
    this.busy = false,
  });

  void _update({int? urgentDays, int? importantDays}) {
    final urgent = urgentDays ?? settings.urgentDays;
    final important = importantDays ?? settings.importantDays;
    onChanged(
      HomeworkSettings(
        urgentDays: urgent,
        importantDays: important > urgent ? urgent : important,
      ),
    );
  }

  Future<void> _pickDays(
    BuildContext context, {
    required bool important,
  }) async {
    final value = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(
          important
              ? context.t.homework.importantDaysTitle
              : context.t.homework.urgentDaysTitle,
        ),
        children: [
          for (
            var day = 0;
            day <= (important ? settings.urgentDays : 30);
            day++
          )
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, day),
              child: Text(
                day == 0
                    ? context.t.homework.dueToday
                    : context.t.homework.daysLabel(days: day),
              ),
            ),
        ],
      ),
    );
    if (value == null || !context.mounted) return;
    if (important) {
      _update(importantDays: value);
    } else {
      _update(urgentDays: value);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        key: const Key('homework-urgent-days'),
        title: Text(context.t.homework.urgentDaysTitle),
        subtitle: Text(
          context.t.homework.urgentDaysDescription(days: settings.urgentDays),
        ),
        onTap: busy ? null : () => _pickDays(context, important: false),
      ),
      ListTile(
        key: const Key('homework-important-days'),
        title: Text(context.t.homework.importantDaysTitle),
        subtitle: Text(
          context.t.homework.importantDaysDescription(
            days: settings.importantDays,
          ),
        ),
        onTap: busy ? null : () => _pickDays(context, important: true),
      ),
    ],
  );
}
