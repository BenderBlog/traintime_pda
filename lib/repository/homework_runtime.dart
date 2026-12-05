// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synchronized/synchronized.dart';
import 'package:watermeter/controller/homework_controller.dart';
import 'package:watermeter/repository/ids_session/homework_session.dart';
import 'package:watermeter/repository/preference.dart' as preference;
import 'package:watermeter/repository/notification/homework_reminder_service.dart';

class HomeworkRuntime {
  static final _lock = Lock();
  static HomeworkController? _controller;
  static String? _scope;
  static String get currentScope =>
      '${preference.getString(preference.Preference.idsAccount)}|${preference.getString(preference.Preference.currentSemester)}';
  static Future<HomeworkController> open() => _lock.synchronized(() async {
    final account = preference.getString(preference.Preference.idsAccount);
    final semester = preference.getString(
      preference.Preference.currentSemester,
    );
    final scope = '$account|$semester';
    final prefs = await SharedPreferences.getInstance();
    if (_scope != scope || _controller == null) {
      _controller?.dispose();
      _scope = scope;
      await prefs.reload();
      _controller = HomeworkController(
        prefs: prefs,
        account: account,
        semester: semester,
        refreshInterval: const Duration(minutes: 1),
        isCurrent: () => currentScope == scope,
        fetchSnapshot: () => HomeworkSession.forAccount(
          account,
          isScopeCurrent: () => currentScope == scope,
        ).load(),
        updateNotifications: HomeworkReminderService.instance.update,
      );
      await _controller!.rescheduleReminders();
    }
    return _controller!;
  });
  static Future<void> clear() => _lock.synchronized(() async {
    _controller?.dispose();
    _controller = null;
    _scope = null;
    final prefs = await SharedPreferences.getInstance();
    for (final key
        in prefs
            .getKeys()
            .where((key) => key.startsWith('homework.'))
            .toList()) {
      await prefs.remove(key);
    }
    await HomeworkReminderService.instance.cancelHomeworkNotifications();
  });
}
