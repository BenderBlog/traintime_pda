// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
import 'package:watermeter/generated/translations.g.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:synchronized/synchronized.dart';
import 'package:watermeter/repository/ids_session/learning_session.dart';
import 'package:watermeter/repository/preference.dart' as preference;
import 'package:watermeter/model/xidian_ids/homework.dart';
import 'package:watermeter/repository/homework_store.dart';
import 'package:watermeter/repository/homework_settings_store.dart';
import 'package:watermeter/model/xidian_ids/homework_settings.dart';

class HomeworkController extends ChangeNotifier {
  static final _lock = Lock();
  static HomeworkController? _shared;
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
    if (_scope != scope || _shared == null) {
      _shared?.dispose();
      _shared = null;
      _scope = scope;
      await prefs.reload();
      _shared = HomeworkController(
        prefs: prefs,
        account: account,
        semester: semester,
        refreshInterval: const Duration(minutes: 1),
        isCurrent: () => currentScope == scope,
      );
    }
    return _shared!;
  });

  static Future<void> clear() => _lock.synchronized(() async {
    _shared?.dispose();
    _shared = null;
    _scope = null;
    await HomeworkStore.clearAll(await SharedPreferences.getInstance());
  });

  final LearningSession session = LearningSession();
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
  List<Homework> items = [];
  DateTime? syncedAt;
  late HomeworkSettings settings;
  bool loading = false;
  bool busy = false;
  bool _disposed = false;
  String? error;
  HomeworkController({
    required SharedPreferences prefs,
    required String account,
    required String semester,
    this.fetch,
    this.fetchSnapshot,
    this.isCurrent,
    this.refreshInterval = Duration.zero,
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
    loading = true;
    error = null;
    _notify();
    try {
      final snapshot = fetchSnapshot != null
          ? await fetchSnapshot!()
          : fetch == null
          ? await session.getHomework(isCurrent: () => isActive)
          : null;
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
      await destination.save(data, time);
      if (!isActive) return;
      if (snapshot != null &&
          !await _prefs.setString(_semesterPointerKey, snapshot.semester)) {
        throw StateError(t.homework.semesterSaveError);
      }
      if (!isActive) return;
      store = destination;
      items = data;
      syncedAt = time;
    } catch (_) {
      error = syncedAt == null ? t.homework.syncFailed : t.homework.syncCached;
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<void> setHandled(Homework item, bool value) async {
    if (busy || !isActive) return;
    busy = true;
    _notify();
    try {
      await store.setHandled(item, value);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> saveSettings(HomeworkSettings value) async {
    if (busy || !isActive) return;
    busy = true;
    _notify();
    try {
      await settingsStore.save(value);
      settings = value;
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
