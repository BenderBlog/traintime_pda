// Copyright 2026 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0
class HomeworkSettings {
  final int urgentDays;
  final int importantDays;
  const HomeworkSettings({this.urgentDays = 3, this.importantDays = 2})
    : assert(urgentDays >= 0 && urgentDays <= 30),
      assert(importantDays >= 0 && importantDays <= urgentDays);
}
