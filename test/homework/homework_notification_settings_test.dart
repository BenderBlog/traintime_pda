// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watermeter/generated/translations.g.dart';
import 'package:watermeter/page/homework/homework_notification_settings.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';

void main() {
  testWidgets('关闭通知仍可设置分类，缩短紧急天数同步收紧重要阈值', (tester) async {
    var settings = const HomeworkReminderSettings(enabled: false);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: Scaffold(
            body: SingleChildScrollView(
              child: StatefulBuilder(
                builder: (context, setState) => HomeworkNotificationSettings(
                  settings: settings,
                  onChanged: (value) => setState(() => settings = value),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('homework-urgent-days')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 天'));
    await tester.pumpAndSettle();
    expect(settings.urgentDays, 1);
    expect(settings.importantDays, 1);
    expect(settings.enabled, false);
    await tester.tap(find.byKey(const Key('homework-important-days')));
    await tester.pumpAndSettle();
    expect(find.text('2 天'), findsNothing);
    await tester.tap(find.text('截止当天'));
    await tester.pumpAndSettle();
    expect(settings.importantDays, 0);
    await tester.tap(find.text('作业通知'));
    await tester.pumpAndSettle();
    expect(settings.enabled, true);
    expect(settings.urgentDays, 1);
    expect(settings.importantDays, 0);
    expect(tester.takeException(), isNull);
  });
  testWidgets('用户可选择空摘要提醒，总开关关闭后子选项禁用', (tester) async {
    var settings = const HomeworkReminderSettings();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: ThemeData(splashFactory: NoSplash.splashFactory),
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => HomeworkNotificationSettings(
                settings: settings,
                onChanged: (value) => setState(() => settings = value),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('无紧急作业时也提醒'));
    await tester.pumpAndSettle();
    expect(settings.notifyWhenEmpty, isTrue);
    await tester.tap(find.text('作业通知'));
    await tester.pumpAndSettle();
    expect(settings.enabled, isFalse);
    final toggle = tester.widget<SwitchListTile>(
      find.byKey(const Key('homework-notify-empty')),
    );
    expect(toggle.onChanged, isNull);
  });
}
