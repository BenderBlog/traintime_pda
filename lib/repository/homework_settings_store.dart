// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';

class HomeworkSettingsStore {
  final SharedPreferences prefs;
  final String key;
  HomeworkSettingsStore(this.prefs, String account)
    : key = 'homework.settings.${sha256.convert(utf8.encode(account))}';
  HomeworkReminderSettings read() {
    final raw = prefs.getString(key);
    if (raw == null) return const HomeworkReminderSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final hour = map['hour'] as int;
      final minute = map['minute'] as int;
      final rawUrgent = map['urgentDays'];
      final urgentDays = rawUrgent is int && rawUrgent >= 0 && rawUrgent <= 30
          ? rawUrgent
          : 3;
      final rawImportant = map['importantDays'];
      final importantDays =
          rawImportant is int && rawImportant >= 0 && rawImportant <= urgentDays
          ? rawImportant
          : (urgentDays < 2 ? urgentDays : 2);
      if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
        return const HomeworkReminderSettings();
      }
      return HomeworkReminderSettings(
        enabled: map['enabled'] as bool,
        notifyWhenEmpty: map['notifyWhenEmpty'] as bool,
        deadlineReminder: map['deadlineReminder'] as bool,
        hour: hour,
        minute: minute,
        urgentDays: urgentDays,
        importantDays: importantDays,
      );
    } on FormatException {
      return const HomeworkReminderSettings();
    } on TypeError {
      return const HomeworkReminderSettings();
    }
  }

  Future<void> save(HomeworkReminderSettings settings) async {
    if (settings.urgentDays < 0 ||
        settings.urgentDays > 30 ||
        settings.importantDays < 0 ||
        settings.importantDays > settings.urgentDays) {
      throw ArgumentError(t.homework.invalidDays);
    }
    final success = await prefs.setString(
      key,
      jsonEncode({
        'enabled': settings.enabled,
        'notifyWhenEmpty': settings.notifyWhenEmpty,
        'deadlineReminder': settings.deadlineReminder,
        'hour': settings.hour,
        'minute': settings.minute,
        'urgentDays': settings.urgentDays,
        'importantDays': settings.importantDays,
      }),
    );
    if (!success) throw StateError(t.homework.settingsSaveError);
  }
}
