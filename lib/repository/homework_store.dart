// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';

class HomeworkCache {
  final List<Homework> items;
  final DateTime syncedAt;
  const HomeworkCache(this.items, this.syncedAt);
}

class HomeworkStore {
  static Future<void> clearAll(SharedPreferences prefs) async {
    for (final key
        in prefs
            .getKeys()
            .where((key) => key.startsWith('homework.'))
            .toList()) {
      await prefs.remove(key);
    }
  }

  final SharedPreferences prefs;
  final String _key;
  HomeworkStore(this.prefs, {required String account, required String semester})
    : _key =
          'homework.v1.${sha256.convert(utf8.encode(jsonEncode([account, semester])))}';

  String itemKey(Homework item) => jsonEncode([item.courseId, item.id]);

  String get platformSemesterKey => '$_key.platformSemester';

  HomeworkCache? read() {
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      return HomeworkCache(
        (data['items'] as List)
            .map((e) => Homework.fromJson(e as Map<String, dynamic>))
            .toList(),
        DateTime.parse(data['syncedAt'] as String),
      );
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Future<List<Homework>> save(List<Homework> items, DateTime syncedAt) async {
    final previous = read();
    final baseline = previous?.items.map(itemKey).toSet();
    final added = baseline == null
        ? <Homework>[]
        : items.where((item) => !baseline.contains(itemKey(item))).toList();
    final saved = await prefs.setString(
      _key,
      jsonEncode({
        'items': items.map((item) => item.toJson()).toList(),
        'syncedAt': syncedAt.toIso8601String(),
      }),
    );
    if (!saved) throw StateError(t.homework.cacheSaveError);
    return added;
  }

  bool isHandled(Homework item) =>
      (prefs.getStringList('$_key.handled') ?? []).contains(itemKey(item));

  Future<void> setHandled(Homework item, bool handled) async {
    final keys = (prefs.getStringList('$_key.handled') ?? []).toSet();
    if (handled) {
      keys.add(itemKey(item));
    } else {
      keys.remove(itemKey(item));
    }
    if (!await prefs.setStringList('$_key.handled', keys.toList())) {
      throw StateError(t.homework.handledSaveError);
    }
  }
}
