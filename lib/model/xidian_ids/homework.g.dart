// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'homework.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Homework _$HomeworkFromJson(Map<String, dynamic> json) => Homework(
  id: json['id'] as String,
  courseId: json['courseId'] as String,
  courseName: json['courseName'] as String,
  title: json['title'] as String,
  status: $enumDecode(
    _$HomeworkStatusEnumMap,
    json['status'],
    unknownValue: HomeworkStatus.unknown,
  ),
  assignedAt: json['assignedAt'] == null
      ? null
      : DateTime.parse(json['assignedAt'] as String),
  deadline: json['deadline'] == null
      ? null
      : DateTime.parse(json['deadline'] as String),
  type: json['type'] as String?,
  description: json['description'] as String?,
  questionSummary: json['questionSummary'] as String?,
  score: json['score'] as String?,
  attachmentHint: json['attachmentHint'] as String?,
  url: json['url'] as String?,
);

Map<String, dynamic> _$HomeworkToJson(Homework instance) => <String, dynamic>{
  'id': instance.id,
  'courseId': instance.courseId,
  'courseName': instance.courseName,
  'title': instance.title,
  'status': _$HomeworkStatusEnumMap[instance.status]!,
  'assignedAt': instance.assignedAt?.toIso8601String(),
  'deadline': instance.deadline?.toIso8601String(),
  'type': instance.type,
  'description': instance.description,
  'questionSummary': instance.questionSummary,
  'score': instance.score,
  'attachmentHint': instance.attachmentHint,
  'url': instance.url,
};

const _$HomeworkStatusEnumMap = {
  HomeworkStatus.pending: 'pending',
  HomeworkStatus.submitted: 'submitted',
  HomeworkStatus.completed: 'completed',
  HomeworkStatus.unknown: 'unknown',
};
