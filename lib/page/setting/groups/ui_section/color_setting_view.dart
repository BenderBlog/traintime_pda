// Copyright 2026 Traintime PDA Authours, originally by BenderBlog Rodriguez.
// SPDX-License-Identifier: MPL-2.0

import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:signals/signals_flutter.dart';

import 'package:watermeter/controller/theme_controller.dart';
import 'package:watermeter/generated/translations.g.dart';
import 'package:watermeter/page/public_widget/setting/setting_color_choices.dart';
import 'package:watermeter/page/public_widget/setting/setting_control_tile.dart';
import 'package:watermeter/repository/preference.dart' as preference;
import 'package:watermeter/repository/translation_key.dart';
import 'package:watermeter/themes/color_seed.dart';

class ColorSettingView extends StatelessWidget {
  const ColorSettingView({super.key});

  @override
  Widget build(BuildContext context) {
    return SignalBuilder(
      builder: (context) {
        final currentColor = Theme.of(context).colorScheme.primary;
        // iOS has no system wallpaper palette, so this option is Android-only.
        final showDynamicColor = !Platform.isIOS;
        final seeds = ColorSeed.values
            .where((seed) => showDynamicColor || seed != ColorSeed.dynamic)
            .toList();
        final savedColor = preference.getInt(preference.Preference.color);
        final selectedColor =
            showDynamicColor && ThemeController.i.dynamicColorSignal.value
            ? ColorSeed.dynamic.colorOffset
            : seeds.any((seed) => seed.colorOffset == savedColor)
            ? savedColor
            : ColorSeed.indigo.colorOffset;

        return SettingControlTile(
          leading: Icons.color_lens_outlined,
          title: context.t.setting.colorSetting,
          child: SettingColorChoices<int>(
            value: selectedColor,
            options: seeds.map((colorSeed) {
              final index = colorSeed.colorOffset;
              return SettingColorChoice<int>(
                value: index,
                label: context.t.resolveKey(
                  'setting.change_color_dialog.${colorSeed.label}',
                ),
                avatar: colorSeed == ColorSeed.dynamic
                    ? Container(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: SweepGradient(
                            colors: [
                              Colors.red,
                              Colors.orange,
                              Colors.yellow,
                              Colors.green,
                              Colors.cyan,
                              Colors.blue,
                              Colors.purple,
                              Colors.red,
                            ],
                          ),
                        ),
                      )
                    : CircleAvatar(
                        backgroundColor: index == selectedColor
                            ? currentColor
                            : pdaColorScheme[index * 2].primary,
                      ),
              );
            }).toList(),
            onChanged: (value) async {
              await preference.setInt(preference.Preference.color, value);
              ThemeController.i.updateTheme();
            },
          ),
        );
      },
    );
  }
}
