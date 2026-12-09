// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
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
        text: context.t.homework.title,
        isLoad: controller.loading,
        infoText: Text(
          controller.syncedAt == null
              ? context.t.homework.notSynced
              : context.t.homework.cardCounts(
                  pending: pending.length,
                  important: important,
                ),
        ),
        bottomText: Text(
          controller.syncedAt == null
              ? context.t.homework.tapToView
              : urgent == null
              ? context.t.homework.noUrgent
              : context.t.homework.cardDeadline(
                  title: urgent.title,
                  deadline: DateFormat(
                    'MM-dd HH:mm',
                  ).format(urgent.deadline!.toLocal()),
                  days: urgent.remainingDays(now)!,
                ),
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
    name: context.t.homework.title,
    onPressed: () => context.pushReplacementNamed(Routes.homework),
  );
}
