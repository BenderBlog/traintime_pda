// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/page/homework/homework_builder.dart';
import 'package:watermeter/page/homepage/main_page_card.dart';
import 'package:watermeter/page/homepage/small_function_card.dart';
import 'package:watermeter/page/public_widget/context_extension.dart';
import 'package:watermeter/routing/routes.dart';

class HomeworkCard extends StatelessWidget {
  const HomeworkCard({super.key});
  @override
  Widget build(BuildContext context) => HomeworkBuilder(
    builder: (context, controller) {
      final now = DateTime.now();
      HomeworkSection section(Homework item) => item.sectionAt(
        now,
        handled: controller.isHandled(item),
        urgentDays: controller.settings.urgentDays,
        importantDays: controller.settings.importantDays,
      );
      final pending =
          controller.items
              .where(
                (item) => [
                  HomeworkSection.important,
                  HomeworkSection.urgent,
                  HomeworkSection.pending,
                ].contains(section(item)),
              )
              .toList()
            ..sort(
              (a, b) => (a.deadline ?? DateTime(9999)).compareTo(
                b.deadline ?? DateTime(9999),
              ),
            );
      final important = pending
          .where((item) => section(item) == HomeworkSection.important)
          .length;
      final urgent = pending
          .where(
            (item) => [
              HomeworkSection.important,
              HomeworkSection.urgent,
            ].contains(section(item)),
          )
          .firstOrNull;
      return MainPageCard(
        icon: Icons.assignment_outlined,
        text: '作业',
        isLoad: controller.loading,
        infoText: Text(
          controller.syncedAt == null
              ? '作业 · 尚未同步'
              : '未交 ${pending.length} 项 · 重要且紧急 $important 项',
        ),
        bottomText: Text(
          controller.syncedAt == null
              ? '点击查看作业'
              : urgent == null
              ? '暂无紧急作业'
              : '${urgent.title} · ${DateFormat('MM-dd HH:mm').format(urgent.deadline!.toLocal())} · 剩余 ${urgent.remainingDays(now)} 天',
        ),
        onPressed: () => context.pushReplacementNamed(Routes.homework),
      );
    },
  );
}

class HomeworkToolboxCard extends StatelessWidget {
  const HomeworkToolboxCard({super.key});
  @override
  Widget build(BuildContext context) => SmallFunctionCard(
    icon: Icons.assignment_outlined,
    name: '作业',
    onPressed: () => context.pushReplacementNamed(Routes.homework),
  );
}
