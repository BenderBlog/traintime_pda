// Copyright 2023-2025 BenderBlog Rodriguez and contributors
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

package io.github.benderblog.traintime_pda.widget.classtable

import android.content.Context
import android.util.Log
import io.github.benderblog.traintime_pda.R
import io.github.benderblog.traintime_pda.model.ClassTableConstants
import io.github.benderblog.traintime_pda.model.ClassTableData
import io.github.benderblog.traintime_pda.model.ClassTableWidgetData
import io.github.benderblog.traintime_pda.model.ClassTableWidgetLoadState
import io.github.benderblog.traintime_pda.model.CustomClass
import io.github.benderblog.traintime_pda.model.ExamData
import io.github.benderblog.traintime_pda.model.ExperimentData
import io.github.benderblog.traintime_pda.model.Source
import io.github.benderblog.traintime_pda.model.TimeLineItem
import io.github.benderblog.traintime_pda.model.endTime
import io.github.benderblog.traintime_pda.model.startTime
import io.github.benderblog.traintime_pda.model.timeRanges
import kotlinx.serialization.json.Json
import java.time.Clock
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.format.DateTimeParseException
import java.time.temporal.ChronoUnit

class ClassTableWidgetDataProvider(
    isShowingToday: Boolean,
    clock: Clock = Clock.systemDefaultZone(),
) {
    private val targetDate = LocalDate.now(clock).plusDays(if (isShowingToday) 0L else 1L)
    val loading = ClassTableWidgetData(targetDate, isShowingToday)

    private companion object {
        const val TAG = "[PDA ClassTableWidget][ClassTableWidgetDataProvider]"
        val json = Json { ignoreUnknownKeys = true }
        val dateFormat = DateTimeFormatter.ofPattern(ClassTableConstants.DATE_FORMAT_STR)
    }

    fun reloadData(context: Context, source: ClassTableDataHolder): ClassTableWidgetData {
        if (!source.isLoggedIn) {
            return loading.copy(status = ClassTableWidgetLoadState.NOT_LOGGED_IN)
        }

        fun error(state: ClassTableWidgetLoadState, cause: Throwable): ClassTableWidgetData {
            Log.e(TAG, "Failed to load widget data: $state", cause)
            return loading.copy(
                status = state,
                errorMessage = cause.localizedMessage ?: context.getString(R.string.widget_classtable_unknown_error)
            )
        }

        val table = source.schoolClassJsonData.mapCatching { json.decodeFromString<ClassTableData>(it) }
            .getOrElse { return error(ClassTableWidgetLoadState.ERROR_COURSE, it) }
        val exams = source.examJsonData.mapCatching { json.decodeFromString<ExamData>(it) }
            .getOrElse { return error(ClassTableWidgetLoadState.ERROR_EXAM, it) }
        val physics = source.physicsExperimentJsonData.decodeList<ExperimentData>()
            .getOrElse { return error(ClassTableWidgetLoadState.ERROR_PHYSICS_EXPERIMENT, it) }
        val other = source.otherExperimentJsonData.decodeList<ExperimentData>()
            .getOrElse { return error(ClassTableWidgetLoadState.ERROR_OTHER_EXPERIMENT, it) }
        val custom = source.customClassJsonData.decodeList<CustomClass>()
            .getOrElse { return error(ClassTableWidgetLoadState.ERROR_COURSE_USER_DEFINED, it) }

        val finished = loading.copy(status = ClassTableWidgetLoadState.FINISHED)
        if (table.termStartDay.isBlank()) return finished

        return try {
            // Older caches can store midnight as noon.
            val start = LocalDate.parse(table.termStartDay, dateFormat).plusWeeks(source.weekSwift)
            if (targetDate < start) return finished

            val weekIndex = ChronoUnit.WEEKS.between(start, targetDate).toInt()
            Log.i(TAG, "Target date: $targetDate, start: $start, week index: $weekIndex")
            val schedules = buildList {
                addClasses(table, weekIndex)
                addExams(exams)
                addExperiments(physics + other)
                addCustomClasses(custom)
                sortBy { it.startTime }
            }
            finished.copy(weekIndex = weekIndex, schedules = schedules)
        } catch (e: DateTimeParseException) {
            Log.e(TAG, "Invalid term start date", e)
            loading.copy(
                status = ClassTableWidgetLoadState.ERROR_OTHER,
                errorMessage = context.getString(R.string.widget_classtable_parse_term_start_time_error)
            )
        } catch (e: Exception) {
            error(ClassTableWidgetLoadState.ERROR_OTHER, e)
        }
    }

    private inline fun <reified T> Result<String?>.decodeList(): Result<List<T>> =
        mapCatching { if (it.isNullOrBlank()) emptyList() else json.decodeFromString<List<T>>(it) }

    private fun MutableList<TimeLineItem>.addClasses(table: ClassTableData, weekIndex: Int) {
        if (weekIndex >= table.semesterLength) return
        val times = ClassTableConstants.CLASS_TIME_POINTS_PAIR
        for (slot in table.timeArrangement) {
            if (slot.day != targetDate.dayOfWeek.value || slot.weekList.getOrNull(weekIndex) != true) continue
            val start = times[(slot.start - 1) * 2]
            val end = times[(slot.stop - 1) * 2 + 1]
            add(
                TimeLineItem(
                    type = Source.SCHOOL,
                    name = table.getClassName(slot),
                    teacher = slot.teacher ?: "未知教师",
                    place = slot.classroom ?: "未安排教室",
                    startTime = targetDate.atTime(start[0], start[1]),
                    endTime = targetDate.atTime(end[0], end[1]),
                    colorIndex = slot.index
                )
            )
        }
    }

    private fun MutableList<TimeLineItem>.addExams(exams: ExamData) {
        for ((index, subject) in exams.subject.withIndex()) {
            val start = subject.startTime.getOrNull() ?: continue
            if (start.toLocalDate() != targetDate) continue
            val end = subject.endTime.getOrNull() ?: continue
            add(
                TimeLineItem(
                    type = Source.EXAM,
                    name = subject.subject,
                    teacher = subject.seat ?: "未知",
                    place = subject.place,
                    startTime = start,
                    endTime = end,
                    colorIndex = index
                )
            )
        }
    }

    private fun MutableList<TimeLineItem>.addExperiments(experiments: List<ExperimentData>) {
        for ((index, experiment) in experiments.withIndex()) {
            for ((start, end) in experiment.timeRanges) {
                if (start.toLocalDate() != targetDate) continue
                add(
                    TimeLineItem(
                        type = Source.EXPERIMENT,
                        name = experiment.name,
                        teacher = experiment.teacher,
                        place = experiment.classroom,
                        startTime = start,
                        endTime = end,
                        colorIndex = index
                    )
                )
            }
        }
    }

    private fun MutableList<TimeLineItem>.addCustomClasses(classes: List<CustomClass>) {
        for ((index, course) in classes.withIndex()) {
            for (range in course.timeRanges) {
                if (range.startTime.toLocalDate() != targetDate) continue
                add(
                    TimeLineItem(
                        type = Source.USER,
                        name = course.name,
                        teacher = course.teacher ?: "未知教师",
                        place = course.classroom ?: "未安排教室",
                        startTime = range.startTime,
                        endTime = range.endTime,
                        colorIndex = index
                    )
                )
            }
        }
    }
}
