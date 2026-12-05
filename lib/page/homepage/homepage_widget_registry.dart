// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'package:watermeter/page/homework/homework_card.dart';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:watermeter/page/homepage/info_widget/aircon_card.dart';
import 'package:watermeter/page/homepage/info_widget/energy_card.dart';
import 'package:watermeter/page/homepage/info_widget/library_card.dart';
import 'package:watermeter/page/homepage/info_widget/school_card_info_card.dart';
import 'package:watermeter/page/homepage/toolbox/class_attendance_card.dart';
import 'package:watermeter/page/homepage/toolbox/dorm_water_card.dart';
import 'package:watermeter/page/homepage/toolbox/empty_classroom_card.dart';
import 'package:watermeter/page/homepage/toolbox/exam_card.dart';
import 'package:watermeter/page/homepage/toolbox/experiment_card.dart';
import 'package:watermeter/page/homepage/toolbox/schoolnet_card.dart';
import 'package:watermeter/page/homepage/toolbox/score_card.dart';
import 'package:watermeter/page/homepage/toolbox/sport_card.dart';
import 'package:watermeter/repository/preference.dart' as prefs;
import 'package:watermeter/generated/translations.g.dart';

typedef HomepageWidgetBuilder =
    Widget Function(BuildContext context, bool editMode);

class HomepageWidgetEntry {
  final String id;
  final String Function(BuildContext) titleBuilder;
  final HomepageWidgetBuilder builder;
  final bool Function()? visible;
  final int gridSpan;

  const HomepageWidgetEntry({
    required this.id,
    required this.titleBuilder,
    required this.builder,
    required this.gridSpan,
    this.visible,
  });
}

const defaultAllOrder = [
  'homework_summary',
  'homework',
  'energy',
  'aircon',
  'library',
  'schoolcard',
  'score',
  'exam',
  'empty_classroom',
  'class_attendance',
  'schoolnet',
  'dorm_water',
  'experiment',
  'sport',
];

final homepageRegistry = <HomepageWidgetEntry>[
  HomepageWidgetEntry(
    id: 'homework_summary',
    titleBuilder: (ctx) => ctx.t.homework.summary,
    gridSpan: 4,
    builder: (_, _) => const HomeworkCard(),
  ),
  HomepageWidgetEntry(
    id: 'homework',
    titleBuilder: (ctx) => ctx.t.homework.title,
    gridSpan: 1,
    builder: (_, _) => const HomeworkToolboxCard(),
  ),
  // ---- 大卡片 ----
  HomepageWidgetEntry(
    id: 'energy',
    titleBuilder: (ctx) => ctx.t.homepage.electricityCard.title,
    gridSpan: 4,
    builder: (_, _) => EnergyCard(),
  ),
  HomepageWidgetEntry(
    id: 'aircon',
    titleBuilder: (ctx) => ctx.t.homepage.airconCard.title,
    gridSpan: 4,
    builder: (_, _) => const AirconCard(),
  ),
  HomepageWidgetEntry(
    id: 'library',
    titleBuilder: (ctx) => ctx.t.homepage.libraryCard.title,
    gridSpan: 4,
    builder: (_, _) => const LibraryCard(),
  ),
  HomepageWidgetEntry(
    id: 'schoolcard',
    titleBuilder: (ctx) => ctx.t.homepage.schoolCardInfoCard.bill,
    gridSpan: 4,
    builder: (_, _) => SchoolCardInfoCard(),
  ),
  // ---- 小格子 ----
  HomepageWidgetEntry(
    id: 'score',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.score,
    gridSpan: 1,
    builder: (_, _) => const ScoreCard(),
  ),
  HomepageWidgetEntry(
    id: 'exam',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.exam,
    gridSpan: 1,
    builder: (_, _) => const ExamCard(),
  ),
  HomepageWidgetEntry(
    id: 'empty_classroom',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.emptyClassroom,
    gridSpan: 1,
    builder: (_, _) => const EmptyClassroomCard(),
  ),
  HomepageWidgetEntry(
    id: 'class_attendance',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.classAttendance,
    gridSpan: 1,
    builder: (_, _) => const ClassAttendanceCard(),
  ),
  HomepageWidgetEntry(
    id: 'schoolnet',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.schoolnet,
    gridSpan: 1,
    builder: (_, _) => const SchoolnetCard(),
  ),
  HomepageWidgetEntry(
    id: 'dorm_water',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.dormWater,
    gridSpan: 1,
    builder: (_, _) => const DormWaterCard(),
  ),
  HomepageWidgetEntry(
    id: 'experiment',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.experiment,
    gridSpan: 1,
    builder: (_, _) => const ExperimentCard(),
    visible: () => prefs.getBool(prefs.Preference.role) == false,
  ),
  HomepageWidgetEntry(
    id: 'sport',
    titleBuilder: (ctx) => ctx.t.homepage.toolbox.sport,
    gridSpan: 1,
    builder: (_, _) => const SportCard(),
    visible: () => prefs.getBool(prefs.Preference.role) == false,
  ),
];

// ---- 顺序读写 ----

List<String> _readOrder(prefs.Preference prefKey) {
  final raw = prefs.getString(prefKey);
  if (raw.isEmpty) return [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) return decoded.cast<String>();
  } catch (_) {}
  return [];
}

List<HomepageWidgetEntry> getOrderedEntries() {
  List<String> saved = _readOrder(prefs.Preference.homepageAllOrder);
  if (saved.isEmpty) {
    final info = _readOrder(prefs.Preference.homepageInfoOrder);
    final small = _readOrder(prefs.Preference.homepageSmallOrder);
    saved = [...info, ...small];
  }
  if (saved.isEmpty) saved = defaultAllOrder;

  final map = {for (var e in homepageRegistry) e.id: e};
  final ordered = <HomepageWidgetEntry>[];
  for (final id in saved) {
    if (map.containsKey(id)) ordered.add(map.remove(id)!);
  }
  ordered.addAll(map.values);

  return ordered.where((e) => e.visible?.call() ?? true).toList();
}

Future<void> saveOrder(List<String> ids) async {
  await prefs.setString(prefs.Preference.homepageAllOrder, jsonEncode(ids));
}

// ---- 隐藏读写 ----

List<String> _readHiddenIds() {
  final raw = prefs.getString(prefs.Preference.homepageHiddenIds);
  if (raw.isEmpty) return [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) return decoded.cast<String>();
  } catch (_) {}
  return [];
}

Future<void> _saveHiddenIds(List<String> ids) async {
  await prefs.setString(prefs.Preference.homepageHiddenIds, jsonEncode(ids));
}

/// 获取已隐藏的条目（从注册表中查，保证顺序和完整性）。
List<HomepageWidgetEntry> getHiddenEntries() {
  final hidden = _readHiddenIds();
  final map = {for (var e in homepageRegistry) e.id: e};
  return hidden
      .where((id) => map.containsKey(id))
      .map((id) => map[id]!)
      .toList();
}

/// 过滤掉已隐藏的条目。
List<HomepageWidgetEntry> filterHidden(List<HomepageWidgetEntry> entries) {
  final hidden = _readHiddenIds().toSet();
  return entries.where((e) => !hidden.contains(e.id)).toList();
}

/// 隐藏一张卡片。
Future<void> hideEntry(String id) async {
  final hidden = _readHiddenIds();
  if (!hidden.contains(id)) {
    hidden.add(id);
    await _saveHiddenIds(hidden);
  }
}

/// 取消隐藏一张卡片。
Future<void> unhideEntry(String id) async {
  final hidden = _readHiddenIds();
  if (hidden.remove(id)) {
    await _saveHiddenIds(hidden);
  }
}

/// 清除所有隐藏。
Future<void> clearHidden() async {
  await prefs.remove(prefs.Preference.homepageHiddenIds);
}

/// 重置为默认顺序并清除隐藏。
Future<void> resetAll() async {
  await prefs.remove(prefs.Preference.homepageAllOrder);
  await prefs.remove(prefs.Preference.homepageInfoOrder);
  await prefs.remove(prefs.Preference.homepageSmallOrder);
  await clearHidden();
}
