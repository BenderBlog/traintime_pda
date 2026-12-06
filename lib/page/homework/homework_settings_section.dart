// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'package:material_ui/material_ui.dart';
import 'package:watermeter/page/homework/homework_builder.dart';
import 'package:watermeter/page/homework/homework_classification_settings.dart';

class HomeworkSettingsSection extends StatelessWidget {
  const HomeworkSettingsSection({super.key});
  @override
  Widget build(BuildContext context) => HomeworkBuilder(
    builder: (context, controller) => Column(
      children: [
        HomeworkClassificationSettings(
          settings: controller.settings,
          busy: controller.busy,
          onChanged: (value) async {
            try {
              await controller.saveSettings(value);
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
      ],
    ),
  );
}
