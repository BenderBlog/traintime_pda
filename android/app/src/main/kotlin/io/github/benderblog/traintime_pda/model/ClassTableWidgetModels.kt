// Copyright 2023-2025 BenderBlog Rodriguez and contributors
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

package io.github.benderblog.traintime_pda.model

import java.time.LocalDate

data class ClassTableWidgetData(
    val date: LocalDate,
    val isShowingToday: Boolean,
    val status: ClassTableWidgetLoadState = ClassTableWidgetLoadState.LOADING,
    val weekIndex: Int = -1,
    val schedules: List<TimeLineItem> = emptyList(),
    val errorMessage: String? = null,
)

enum class ClassTableWidgetLoadState {
    LOADING,
    NOT_LOGGED_IN,
    ERROR_COURSE,
    ERROR_COURSE_USER_DEFINED,
    ERROR_PHYSICS_EXPERIMENT,
    ERROR_OTHER_EXPERIMENT,
    ERROR_EXAM,
    ERROR_OTHER,
    FINISHED,
}
