// Copyright 2023-2025 BenderBlog Rodriguez and contributors
// Copyright 2025 Traintime PDA authors.
// SPDX-License-Identifier: MPL-2.0

import 'package:watermeter/page/setting/password_setting_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ming_cute_icons/ming_cute_icons.dart';
import 'package:watermeter/page/public_widget/context_extension.dart';

import 'package:watermeter/repository/preference.dart' as preference;
import 'package:watermeter/page/homepage/small_function_card.dart';
import 'package:watermeter/routing/routes.dart';
import 'package:watermeter/generated/translations.g.dart';

class SportCard extends StatelessWidget {
  const SportCard({super.key});

  @override
  Widget build(BuildContext context) {
    return SmallFunctionCard(
      // 这张卡片的导航是**异步**的：没设过体育密码时先弹密码设置，
      // 用户确认后才 push。转场要求在 onPressed 的同一帧里完成导航，
      // 这里满足不了，所以显式关掉 —— 否则同一张卡片会出现
      // 「偶尔有转场、偶尔没有」的两套表现，还白付一次截图的开销。
      enableContainerTransform: false,
      onPressed: () async {
        bool isGood = true;
        if (preference.getString(preference.Preference.sportPassword).isEmpty) {
          isGood =
              await showPasswordSettingSheet(
                context: context,
                preferenceKey: preference.Preference.sportPassword,
                titleKey: 'setting.change_sport_title',
              ) ??
              false;
        }
        if (context.mounted && isGood) {
          context.pushReplacementNamed(Routes.sport);
        }
      },
      icon: MingCuteIcons.mgc_run_fill,
      name: context.t.homepage.toolbox.sport,
    );
  }
}
