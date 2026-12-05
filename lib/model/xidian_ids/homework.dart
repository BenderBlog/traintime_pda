// Copyright 2025 BenderBlog Rodriguez and contributors.
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'package:json_annotation/json_annotation.dart';

part 'homework.g.dart';

enum HomeworkStatus { pending, submitted, completed, unknown }

enum HomeworkSection {
  important,
  urgent,
  pending,
  submitted,
  completed,
  overdue,
  handled,
  unknown,
}

@JsonSerializable()
class Homework {
  final String id;
  final String courseId;
  final String courseName;
  final String title;
  @JsonKey(unknownEnumValue: HomeworkStatus.unknown)
  final HomeworkStatus status;
  final DateTime? assignedAt;
  final DateTime? deadline;
  final String? type;
  final String? description;
  final String? questionSummary;
  final String? score;
  final String? attachmentHint;
  final String? url;

  const Homework({
    required this.id,
    required this.courseId,
    required this.courseName,
    required this.title,
    required this.status,
    this.assignedAt,
    this.deadline,
    this.type,
    this.description,
    this.questionSummary,
    this.score,
    this.attachmentHint,
    this.url,
  });

  factory Homework.fromJson(Map<String, dynamic> json) =>
      _$HomeworkFromJson(json);
  Map<String, dynamic> toJson() => _$HomeworkToJson(this);

  bool get isRequired => type != null && type!.trim().isNotEmpty
      ? type!.trim() == '必做'
      : '$title ${description ?? ''}'.contains('必做');

  int? remainingDays(DateTime now) {
    final due = deadline?.toLocal();
    if (due == null) return null;
    final today = now.toLocal();
    return DateTime.utc(
      due.year,
      due.month,
      due.day,
    ).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
  }

  HomeworkSection sectionAt(
    DateTime now, {
    bool handled = false,
    int urgentDays = 3,
    int importantDays = 2,
  }) {
    if (status == HomeworkStatus.submitted) return HomeworkSection.submitted;
    if (status == HomeworkStatus.completed) return HomeworkSection.completed;
    if (status == HomeworkStatus.unknown) return HomeworkSection.unknown;
    if (deadline != null && !now.isBefore(deadline!)) {
      return HomeworkSection.overdue;
    }
    if (handled) return HomeworkSection.handled;
    final days = remainingDays(now);
    if (days == null) return HomeworkSection.pending;
    if (isRequired && days <= importantDays) return HomeworkSection.important;
    if (days <= urgentDays) return HomeworkSection.urgent;
    return HomeworkSection.pending;
  }
}

class HomeworkSnapshot {
  final String semester;
  final List<Homework> items;
  const HomeworkSnapshot(this.semester, this.items);
}
