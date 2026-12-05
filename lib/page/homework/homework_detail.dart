// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';

Future<void> openHomeworkPlatform(BuildContext context, [String? url]) async {
  final uri = Uri.tryParse(url ?? 'https://xdspoc.xidian.edu.cn');
  if (uri == null ||
      uri.scheme != 'https' ||
      !(uri.host == 'chaoxing.com' ||
          uri.host.endsWith('.chaoxing.com') ||
          uri.host == 'xdspoc.xidian.edu.cn')) {
    return;
  }
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw StateError('open failed');
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.t.homework.openError)));
    }
  }
}

class HomeworkDetail extends StatelessWidget {
  final Homework item;
  final HomeworkController controller;
  const HomeworkDetail({
    super.key,
    required this.item,
    required this.controller,
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t.homework.detailTitle)),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(item.title, style: Theme.of(context).textTheme.headlineSmall),
          for (final entry in <String, String?>{
            context.t.homework.course: item.courseName,
            context.t.homework.platformStatus: switch (item.status) {
              HomeworkStatus.pending => context.t.homework.pending,
              HomeworkStatus.submitted => context.t.homework.submitted,
              HomeworkStatus.completed => context.t.homework.completed,
              HomeworkStatus.unknown => context.t.homework.unknown,
            },
            context.t.homework.assignedAt: item.assignedAt
                ?.toLocal()
                .toString(),
            context.t.homework.deadline: item.deadline?.toLocal().toString(),
            context.t.homework.score: item.score,
          }.entries)
            ListTile(
              title: Text(entry.key),
              subtitle: SelectableText(
                entry.value ?? context.t.homework.unknown,
              ),
            ),
          SwitchListTile(
            title: Text(context.t.homework.localHandled),
            subtitle: Text(context.t.homework.localHandledDescription),
            value: controller.isHandled(item),
            onChanged: controller.busy
                ? null
                : (value) async {
                    try {
                      await controller.setHandled(item, value);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(context.t.homework.saveError)),
                        );
                      }
                    }
                  },
          ),
          if (controller.error != null) Text(controller.error!),
          FilledButton(
            onPressed: () => openHomeworkPlatform(context, item.url),
            child: Text(context.t.homework.openPlatform),
          ),
        ],
      ),
    ),
  );
}
