// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/model/xidian_ids/homework_settings.dart';

class HomeworkSettingsStore {
  final SharedPreferences prefs;
  final String key;
  HomeworkSettingsStore(this.prefs, String account)
    : key = 'homework.settings.${sha256.convert(utf8.encode(account))}';
  HomeworkSettings read() {
    final raw = prefs.getString(key);
    if (raw == null) return const HomeworkSettings();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final rawUrgent = map['urgentDays'];
      final urgentDays = rawUrgent is int && rawUrgent >= 0 && rawUrgent <= 30
          ? rawUrgent
          : 3;
      final rawImportant = map['importantDays'];
      final importantDays =
          rawImportant is int && rawImportant >= 0 && rawImportant <= urgentDays
          ? rawImportant
          : (urgentDays < 2 ? urgentDays : 2);
      return HomeworkSettings(
        urgentDays: urgentDays,
        importantDays: importantDays,
      );
    } on FormatException {
      return const HomeworkSettings();
    } on TypeError {
      return const HomeworkSettings();
    }
  }

  Future<void> save(HomeworkSettings settings) async {
    if (settings.urgentDays < 0 ||
        settings.urgentDays > 30 ||
        settings.importantDays < 0 ||
        settings.importantDays > settings.urgentDays) {
      throw ArgumentError(t.homework.invalidDays);
    }
    final success = await prefs.setString(
      key,
      jsonEncode({
        'urgentDays': settings.urgentDays,
        'importantDays': settings.importantDays,
      }),
    );
    if (!success) throw StateError(t.homework.settingsSaveError);
  }
}
