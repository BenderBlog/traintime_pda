// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watermeter/page/homework/homework_builder.dart';
import 'package:watermeter/page/homework/homework_notification_settings.dart';
import 'package:watermeter/repository/notification/homework_reminder_service.dart';

class HomeworkSettingsSection extends StatelessWidget {
  const HomeworkSettingsSection({super.key});
  @override
  Widget build(BuildContext context) => HomeworkBuilder(
    builder: (context, controller) => Column(
      children: [
        HomeworkNotificationSettings(
          settings: controller.settings,
          busy: controller.busy,
          onChanged: (value) async {
            try {
              await controller.saveSettings(value);
              if (value.enabled &&
                  !await HomeworkReminderService.instance
                      .checkNotificationPermission()) {
                await HomeworkReminderService.instance
                    .requestNotificationPermission();
                await controller.rescheduleReminders();
              }
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.t.homework.settingsError)),
                );
              }
            }
          },
        ),
        if (controller.error != null) Text(controller.error!),
        if (controller.reminderNotice != null) Text(controller.reminderNotice!),
      ],
    ),
  );
}
