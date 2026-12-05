// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:material_ui/material_ui.dart';
import 'package:watermeter/generated/translations.g.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';

class HomeworkNotificationSettings extends StatelessWidget {
  final HomeworkReminderSettings settings;
  final ValueChanged<HomeworkReminderSettings> onChanged;
  final bool busy;
  const HomeworkNotificationSettings({
    super.key,
    required this.settings,
    required this.onChanged,
    this.busy = false,
  });

  void _update({
    bool? enabled,
    bool? notifyWhenEmpty,
    bool? deadlineReminder,
    TimeOfDay? time,
    int? urgentDays,
    int? importantDays,
  }) {
    final urgent = urgentDays ?? settings.urgentDays;
    final important = importantDays ?? settings.importantDays;
    onChanged(
      HomeworkReminderSettings(
        enabled: enabled ?? settings.enabled,
        notifyWhenEmpty: notifyWhenEmpty ?? settings.notifyWhenEmpty,
        deadlineReminder: deadlineReminder ?? settings.deadlineReminder,
        hour: time?.hour ?? settings.hour,
        minute: time?.minute ?? settings.minute,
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
        title: Text(important ? '必做作业提前几天列为重要且紧急' : '提前几天算紧急'),
        children: [
          for (
            var day = 0;
            day <= (important ? settings.urgentDays : 30);
            day++
          )
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, day),
              child: Text(day == 0 ? '截止当天' : '$day 天'),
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
        title: const Text('提前几天算紧急'),
        subtitle: Text('${settings.urgentDays} 天 · 按日历日期计算，0 天表示截止当天'),
        enabled: !busy,
        onTap: busy ? null : () => _pickDays(context, important: false),
      ),
      ListTile(
        key: const Key('homework-important-days'),
        title: const Text('必做作业提前几天列为重要且紧急'),
        subtitle: Text('${settings.importantDays} 天 · 不超过紧急天数，缩短紧急天数时同步缩短'),
        enabled: !busy,
        onTap: busy ? null : () => _pickDays(context, important: true),
      ),
      SwitchListTile(
        title: Text(context.t.homework.notify),
        value: settings.enabled,
        onChanged: busy ? null : (value) => _update(enabled: value),
      ),
      SwitchListTile(
        key: const Key('homework-notify-empty'),
        title: Text(context.t.homework.notifyEmpty),
        subtitle: Text(context.t.homework.notifyEmptyDescription),
        value: settings.notifyWhenEmpty,
        onChanged: busy || !settings.enabled
            ? null
            : (value) => _update(notifyWhenEmpty: value),
      ),
      SwitchListTile(
        title: Text(context.t.homework.deadlineReminder),
        value: settings.deadlineReminder,
        onChanged: busy || !settings.enabled
            ? null
            : (value) => _update(deadlineReminder: value),
      ),
      ListTile(
        title: Text(context.t.homework.dailyTime),
        subtitle: Text(
          '${settings.hour.toString().padLeft(2, '0')}:${settings.minute.toString().padLeft(2, '0')}',
        ),
        enabled: !busy && settings.enabled,
        onTap: busy || !settings.enabled
            ? null
            : () async {
                final time = await showTimePicker(
                  context: context,
                  initialTime: TimeOfDay(
                    hour: settings.hour,
                    minute: settings.minute,
                  ),
                );
                if (time != null && context.mounted) _update(time: time);
              },
      ),
    ],
  );
}
