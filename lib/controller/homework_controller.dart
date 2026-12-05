// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/homework_store.dart';
import 'package:watermeter/repository/homework_settings_store.dart';
import 'package:watermeter/repository/notification/homework_reminder_plan.dart';

class HomeworkController extends ChangeNotifier {
  HomeworkStore store;
  final SharedPreferences _prefs;
  final String _account;
  late final String _semesterPointerKey;
  final HomeworkSettingsStore settingsStore;
  final Future<List<Homework>> Function()? fetch;
  final Future<HomeworkSnapshot> Function()? fetchSnapshot;
  final bool Function()? isCurrent;
  final Duration refreshInterval;
  DateTime? _lastAttempt;
  final Future<void> Function(HomeworkController, List<Homework>)?
  updateNotifications;
  List<Homework> items = [];
  DateTime? syncedAt;
  late HomeworkReminderSettings settings;
  bool loading = false;
  bool busy = false;
  bool _disposed = false;
  String? error;
  String? reminderNotice;
  static String get _notificationError => t.homework.notificationError;
  HomeworkController({
    required SharedPreferences prefs,
    required String account,
    required String semester,
    this.fetch,
    this.fetchSnapshot,
    this.isCurrent,
    this.refreshInterval = Duration.zero,
    this.updateNotifications,
  }) : _prefs = prefs,
       _account = account,
       store = HomeworkStore(prefs, account: account, semester: semester),
       settingsStore = HomeworkSettingsStore(prefs, account) {
    _semesterPointerKey = store.platformSemesterKey;
    final lastSemester = prefs.getString(_semesterPointerKey);
    if (lastSemester != null) {
      store = HomeworkStore(prefs, account: account, semester: lastSemester);
    }
    final cache = store.read();
    items = cache?.items ?? [];
    syncedAt = cache?.syncedAt;
    settings = settingsStore.read();
  }
  void _notify() {
    if (isActive) notifyListeners();
  }

  bool get isActive => !_disposed && (isCurrent?.call() ?? true);
  Future<void> rescheduleReminders() async {
    await _updateNotifications([]);
    _notify();
  }

  bool isHandled(Homework item) => store.isHandled(item);
  Future<void> refresh() async {
    if (loading || !isActive) return;
    final now = DateTime.now();
    if (_lastAttempt != null &&
        now.difference(_lastAttempt!) < refreshInterval) {
      error = t.homework.syncCooldown;
      _notify();
      return;
    }
    _lastAttempt = now;
    if (fetch == null && fetchSnapshot == null) {
      error = t.homework.syncUnavailable;
      _notify();
      return;
    }
    loading = true;
    error = null;
    _notify();
    try {
      final snapshot = await fetchSnapshot?.call();
      final data = snapshot?.items ?? await fetch!();
      if (!isActive) return;
      final destination = snapshot == null
          ? store
          : HomeworkStore(
              _prefs,
              account: _account,
              semester: snapshot.semester,
            );
      final time = DateTime.now();
      final added = await destination.save(data, time);
      if (!isActive) return;
      if (snapshot != null &&
          !await _prefs.setString(_semesterPointerKey, snapshot.semester)) {
        throw StateError(t.homework.semesterSaveError);
      }
      if (!isActive) return;
      store = destination;
      items = data;
      syncedAt = time;
      await _updateNotifications(added);
    } catch (_) {
      error = syncedAt == null ? t.homework.syncFailed : t.homework.syncCached;
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> _updateNotifications(List<Homework> added) async {
    if (!isActive) return;
    try {
      await updateNotifications?.call(this, added);
      if (error == _notificationError) error = null;
    } catch (_) {
      error = _notificationError;
    }
  }

  Future<void> setHandled(Homework item, bool value) async {
    if (busy || !isActive) return;
    busy = true;
    _notify();
    try {
      await store.setHandled(item, value);
      await _updateNotifications([]);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> saveSettings(HomeworkReminderSettings value) async {
    if (busy || !isActive) return;
    busy = true;
    _notify();
    try {
      await settingsStore.save(value);
      settings = value;
      await _updateNotifications([]);
    } finally {
      busy = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
