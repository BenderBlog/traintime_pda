// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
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
      ).showSnackBar(const SnackBar(content: Text('无法打开西电智课，请稍后重试')));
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
    appBar: AppBar(title: const Text('作业信息')),
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(item.title, style: Theme.of(context).textTheme.headlineSmall),
          for (final entry in <String, String?>{
            '课程': item.courseName,
            '平台状态': switch (item.status) {
              HomeworkStatus.pending => '未交',
              HomeworkStatus.submitted => '待批阅',
              HomeworkStatus.completed => '已完成',
              HomeworkStatus.unknown => '未知',
            },
            '布置时间': item.assignedAt?.toLocal().toString(),
            '截止时间': item.deadline?.toLocal().toString(),
            '得分': item.score,
          }.entries)
            ListTile(
              title: Text(entry.key),
              subtitle: SelectableText(entry.value ?? '未知'),
            ),
          SwitchListTile(
            title: const Text('本地已处理'),
            subtitle: const Text('仅影响本机列表和提醒，不改变平台提交状态'),
            value: controller.isHandled(item),
            onChanged: controller.busy
                ? null
                : (value) async {
                    try {
                      await controller.setHandled(item, value);
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('保存失败，请重试')),
                        );
                      }
                    }
                  },
          ),
          if (controller.error != null) Text(controller.error!),
          FilledButton(
            onPressed: () => openHomeworkPlatform(context, item.url),
            child: const Text('在西电智课中打开'),
          ),
        ],
      ),
    ),
  );
}
