// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:watermeter/page/homework/homework_builder.dart';
import 'package:watermeter/page/homework/homework_list.dart';
import 'package:watermeter/page/homework/homework_detail.dart';
import 'package:watermeter/page/homework/homework_settings_section.dart';

class HomeworkPage extends StatelessWidget {
  const HomeworkPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(context.t.homework.title),
      actions: [
        IconButton(
          tooltip: context.t.homework.classificationSettings,
          icon: const Icon(Icons.tune),
          onPressed: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (context) => const SafeArea(
              child: SingleChildScrollView(child: HomeworkSettingsSection()),
            ),
          ),
        ),
        IconButton(
          tooltip: context.t.homework.openPlatform,
          onPressed: () => openHomeworkPlatform(context),
          icon: const Icon(Icons.open_in_new),
        ),
      ],
    ),
    body: HomeworkBuilder(
      builder: (context, controller) => Column(
        children: [
          if (controller.loading) const LinearProgressIndicator(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              controller.syncedAt == null
                  ? context.t.homework.noSyncData
                  : context.t.homework.lastSynced(
                      time: DateFormat(
                        'yyyy-MM-dd HH:mm',
                      ).format(controller.syncedAt!.toLocal()),
                    ),
            ),
          ),
          TextButton.icon(
            onPressed: controller.loading ? null : controller.refresh,
            icon: const Icon(Icons.sync),
            label: Text(
              controller.loading
                  ? context.t.homework.syncing
                  : context.t.homework.sync,
            ),
          ),
          if (controller.error != null)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(controller.error!),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: controller.refresh,
              child: HomeworkList(
                items: controller.items,
                urgentDays: controller.settings.urgentDays,
                importantDays: controller.settings.importantDays,
                now: DateTime.now(),
                isHandled: controller.isHandled,
                onOpen: (item) => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) =>
                        HomeworkDetail(item: item, controller: controller),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
